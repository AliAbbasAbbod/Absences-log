import 'dart:io';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:open_filex/open_filex.dart';
import 'package:intl/intl.dart';
import '../models/student.dart';
import '../models/session.dart';

import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

class ExcelService {
  Future<List<Student>> fetchStudentsFromUrl(String url) async {
    try {
      String csvUrl = url;
      if (url.contains('/edit')) {
        String gidPart = "";
        final gidMatch = RegExp(r'gid=([0-9]+)').firstMatch(url);
        if (gidMatch != null) {
          gidPart = "&gid=${gidMatch.group(1)}";
        }
        csvUrl = url.replaceAll(
          RegExp(r'/edit.*'),
          '/export?format=csv$gidPart',
        );
      }

      final response = await http.get(Uri.parse(csvUrl));

      if (response.statusCode == 200) {
        String content = response.body;
        try {
          content = utf8.decode(response.bodyBytes);
        } catch (e) {
          content = response.body;
        }

        List<Student> students = [];
        List<String> lines = content.split('\n');

        int nameIndex = -1;
        int noteIndex = -1;

        for (int i = 0; i < lines.length; i++) {
          List<String> row = lines[i].split(',');
          if (row.isEmpty) continue;

          if (nameIndex == -1) {
            for (int c = 0; c < row.length; c++) {
              String cell = row[c].trim().toLowerCase();
              if (cell == "name" ||
                  cell == "الاسم" ||
                  cell.contains("الطالب")) {
                nameIndex = c;
              } else if (cell == "notes" ||
                  cell == "الملاحظات" ||
                  cell == "ملاحظات") {
                noteIndex = c;
              }
            }
            if (nameIndex != -1) continue;
          }

          if (nameIndex == -1 && i > 5 && row.isNotEmpty && row[0].length > 2) {
            nameIndex = 0;
          }

          if (nameIndex != -1 && row.length > nameIndex) {
            String name = row[nameIndex].trim();
            if (name.startsWith('"') && name.endsWith('"')) {
              name = name.substring(1, name.length - 1);
            }

            String? notes;
            if (noteIndex != -1 && row.length > noteIndex) {
              notes = row[noteIndex].trim();
              if (notes.startsWith('"') && notes.endsWith('"')) {
                notes = notes.substring(1, notes.length - 1);
              }
              if (notes.isEmpty) notes = null;
            }

            if (name.isNotEmpty &&
                name.toLowerCase() != "name" &&
                name.toLowerCase() != "الاسم") {
              students.add(Student(name: name, notes: notes));
            }
          }
        }
        return students;
      } else {
        throw Exception('Failed to load students: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint("Error fetching students: $e");
      rethrow;
    }
  }

  Future<List<Student>> pickAndParseExcel() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
    );

    if (result != null) {
      File file = File(result.files.single.path!);
      var bytes = file.readAsBytesSync();
      var excel = Excel.decodeBytes(bytes);

      List<Student> students = [];

      for (var table in excel.tables.keys) {
        var sheet = excel.tables[table];
        if (sheet == null) continue;

        int nameColumnIndex = -1;
        int noteColumnIndex = -1;
        int headerRowIndex = -1;

        for (int r = 0; r < sheet.rows.length; r++) {
          if (r > 20) break;
          var row = sheet.rows[r];
          for (int c = 0; c < row.length; c++) {
            var cell = row[c];
            if (cell == null) continue;
            var value = cell.value;
            String text = value.toString().trim().toLowerCase();
            if (text == "name" ||
                text == "student" ||
                text == "الاسم" ||
                text.contains("الطالب")) {
              nameColumnIndex = c;
              headerRowIndex = r;
            } else if (text == "notes" ||
                text == "الملاحظات" ||
                text == "ملاحظات") {
              noteColumnIndex = c;
            }
          }
          if (nameColumnIndex != -1 && headerRowIndex == r) break;
        }

        if (nameColumnIndex == -1) {
          for (int r = 0; r < sheet.rows.length; r++) {
            if (r > 10) break;
            var row = sheet.rows[r];
            for (int c = 0; c < row.length; c++) {
              var cell = row[c];
              if (cell != null &&
                  cell.value != null &&
                  cell.value.toString().length > 2) {
                nameColumnIndex = c;
                break;
              }
            }
            if (nameColumnIndex != -1) break;
          }
        }

        if (nameColumnIndex == -1) nameColumnIndex = 0;

        for (int r = 0; r < sheet.rows.length; r++) {
          if (r == headerRowIndex) continue;
          var row = sheet.rows[r];
          if (row.isEmpty || row.length <= nameColumnIndex) continue;
          var cell = row[nameColumnIndex];
          if (cell != null && cell.value != null) {
            String name = cell.value.toString().trim();
            String? notes;
            if (noteColumnIndex != -1 && row.length > noteColumnIndex) {
              var noteCell = row[noteColumnIndex];
              if (noteCell != null && noteCell.value != null) {
                notes = noteCell.value.toString().trim();
                if (notes.isEmpty) notes = null;
              }
            }
            if (name.isNotEmpty &&
                name.toLowerCase() != "name" &&
                name.toLowerCase() != "الاسم") {
              students.add(Student(name: name, notes: notes));
            }
          }
        }
        if (students.isNotEmpty) break;
      }
      return students;
    }
    return [];
  }

  String _getAbsenceStatus(int count) {
    if (count == 0) return " ";
    if (count == 1) return "تنبيه";
    if (count == 2) return "إنذار";
    if (count == 3) return "إنذار نهائي";
    if (count == 4) return "تعهد خطي";
    if (count >= 5) return "رسوب بالغياب";
    return "لا شيء";
  }

  Future<String?> exportReport(
    List<Student> students,
    String fileName, {
    String? lecturerName,
    String? academicTitle,
    String? stageName,
    String? subjectName,
    int? currentLectureNumber,
    String? currentLectureType,
    String? currentSessionKey,
    Map<String, Session>? sessions,
  }) async {
    try {
      var excel = Excel.createExcel();
      Sheet sheetObject = excel['Sheet1'];
      sheetObject.isRTL = true;
      int currentRow = 0;

      // Header title
      sheetObject.appendRow([
        TextCellValue("سجل الحضور والغياب للعام الدراسي 2025-2026"),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
      ]);
      sheetObject.merge(
        CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: currentRow),
        CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: currentRow),
      );
      currentRow++;

      sheetObject.appendRow([
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
      ]);
      currentRow++;

      if (lecturerName != null && lecturerName.isNotEmpty) {
        String info = academicTitle != null
            ? "$academicTitle $lecturerName"
            : lecturerName;
        sheetObject.appendRow([
          TextCellValue("التدريسي: $info"),
          TextCellValue(""),
          TextCellValue(""),
          TextCellValue(""),
          TextCellValue(""),
        ]);
        sheetObject.merge(
          CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: currentRow),
          CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: currentRow),
        );
        currentRow++;
      }

      if (stageName != null && stageName.isNotEmpty) {
        sheetObject.appendRow([
          TextCellValue("المرحلة: $stageName"),
          TextCellValue(""),
          TextCellValue(""),
          TextCellValue(""),
          TextCellValue(""),
        ]);
        sheetObject.merge(
          CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: currentRow),
          CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: currentRow),
        );
        currentRow++;
      }

      if (subjectName != null && subjectName.isNotEmpty) {
        sheetObject.appendRow([
          TextCellValue("المادة: $subjectName"),
          TextCellValue(""),
          TextCellValue(""),
          TextCellValue(""),
          TextCellValue(""),
        ]);
        sheetObject.merge(
          CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: currentRow),
          CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: currentRow),
        );
        currentRow++;
      }

      sheetObject.appendRow([
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
      ]);

      Set<String> allDates = {};
      for (var s in students) {
        allDates.addAll(s.history.keys);
      }
      List<String> sortedDates = allDates.toList()..sort();

      // Lecture details row
      List<TextCellValue> details = [
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
      ];
      for (var date in sortedDates) {
        String val = "";
        if (sessions?.containsKey(date) ?? false) {
          val =
              "م. ${sessions![date]!.lectureNumber} - ${sessions[date]!.lectureType}";
        } else if (date == currentSessionKey && currentLectureNumber != null) {
          val = "م. $currentLectureNumber - ${currentLectureType ?? ""}";
        }
        details.add(TextCellValue(val));
      }
      sheetObject.appendRow(details);

      // Headers
      List<TextCellValue> headers = [
        TextCellValue("ت"),
        TextCellValue("الاسم"),
        TextCellValue("الملاحظات"),
        TextCellValue("عدد الغيابات"),
        TextCellValue("حالة الغياب"),
      ];
      for (var date in sortedDates) {
        String label = date;
        try {
          label = DateFormat('yyyy/MM/dd hh:mm a').format(DateTime.parse(date));
        } catch (e) {}
        headers.add(TextCellValue(label));
      }
      sheetObject.appendRow(headers);

      var active = students.where((s) => !s.isArchived).toList();
      var redStyle = CellStyle(
        backgroundColorHex: ExcelColor.red,
        fontColorHex: ExcelColor.white,
        bold: true,
      );

      for (int i = 0; i < active.length; i++) {
        var s = active[i];
        sheetObject.appendRow([
          IntCellValue(i + 1),
          TextCellValue(s.name),
          TextCellValue(s.notes ?? ""),
          TextCellValue(s.absenceCount.toString()),
          TextCellValue(_getAbsenceStatus(s.absenceCount)),
        ]);
        int r = sheetObject.maxRows - 1;
        int c = 5;
        for (var date in sortedDates) {
          if (s.history.containsKey(date)) {
            bool present = s.history[date] ?? true;
            sheetObject.updateCell(
              CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r),
              TextCellValue(present ? "حاضر" : "غائب"),
              cellStyle: present ? null : redStyle,
            );
          } else {
            sheetObject.updateCell(
              CellIndex.indexByColumnRow(columnIndex: c, rowIndex: r),
              TextCellValue("-"),
            );
          }
          c++;
        }
      }

      // Summary
      var amberStyle = CellStyle(
        bold: true,
        backgroundColorHex: ExcelColor.amber,
      );
      List<CellValue> summary = [
        TextCellValue("عدد الغياب الكلي:"),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
      ];
      for (var date in sortedDates) {
        summary.add(
          IntCellValue(active.where((s) => s.history[date] == false).length),
        );
      }
      sheetObject.appendRow(summary);
      int sumR = sheetObject.maxRows - 1;
      for (int i = 0; i < summary.length; i++) {
        sheetObject.updateCell(
          CellIndex.indexByColumnRow(columnIndex: i, rowIndex: sumR),
          summary[i],
          cellStyle: amberStyle,
        );
      }

      var bytes = excel.save();
      if (bytes == null) return null;
      String fn =
          "${fileName}_Report_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.xlsx";

      if (Platform.isAndroid || Platform.isIOS) {
        Directory? dir;
        if (Platform.isAndroid) {
          dir = Directory('/storage/emulated/0/Download');
          if (!await dir.exists()) dir = await getExternalStorageDirectory();
        } else {
          dir = await getApplicationDocumentsDirectory();
        }
        final file = File('${dir!.path}/$fn');
        await file.writeAsBytes(bytes);
        try {
          await OpenFilex.open(file.path);
        } catch (e) {}
        return file.path;
      } else {
        String? out = await FilePicker.platform.saveFile(
          dialogTitle: 'حفظ التقرير',
          fileName: fn,
          type: FileType.custom,
          allowedExtensions: ['xlsx'],
        );
        if (out != null) {
          if (!out.endsWith('.xlsx')) out += '.xlsx';
          final file = File(out);
          await file.create(recursive: true);
          await file.writeAsBytes(bytes);
          try {
            await OpenFilex.open(out);
          } catch (e) {}
          return out;
        }
        return "CANCELLED";
      }
    } catch (e) {
      debugPrint("Excel save error: $e");
      return null;
    }
  }

  Future<void> shareReport(
    List<Student> students,
    String fileName, {
    String? lecturerName,
    String? academicTitle,
    String? stageName,
    String? subjectName,
    int? currentLectureNumber,
    String? currentLectureType,
    String? currentSessionKey,
    Map<String, Session>? sessions,
  }) async {
    try {
      var excel = Excel.createExcel();
      Sheet sheetObject = excel['Sheet1'];
      sheetObject.isRTL = true;
      int currentRow = 0;

      sheetObject.appendRow([
        TextCellValue("سجل الحضور والغياب للعام الدراسي 2025-2026"),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
      ]);
      sheetObject.merge(
        CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: currentRow),
        CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: currentRow),
      );
      currentRow++;
      sheetObject.appendRow([
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
      ]);
      currentRow++;

      if (lecturerName != null) {
        String info = academicTitle != null
            ? "$academicTitle $lecturerName"
            : lecturerName;
        sheetObject.appendRow([
          TextCellValue("التدريسي: $info"),
          TextCellValue(""),
          TextCellValue(""),
          TextCellValue(""),
          TextCellValue(""),
        ]);
        sheetObject.merge(
          CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: currentRow),
          CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: currentRow),
        );
        currentRow++;
      }
      if (stageName != null) {
        sheetObject.appendRow([
          TextCellValue("المرحلة: $stageName"),
          TextCellValue(""),
          TextCellValue(""),
          TextCellValue(""),
          TextCellValue(""),
        ]);
        sheetObject.merge(
          CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: currentRow),
          CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: currentRow),
        );
        currentRow++;
      }
      if (subjectName != null) {
        sheetObject.appendRow([
          TextCellValue("المادة: $subjectName"),
          TextCellValue(""),
          TextCellValue(""),
          TextCellValue(""),
          TextCellValue(""),
        ]);
        sheetObject.merge(
          CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: currentRow),
          CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: currentRow),
        );
        currentRow++;
      }

      sheetObject.appendRow([
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
      ]);

      Set<String> allDates = {};
      for (var s in students) {
        allDates.addAll(s.history.keys);
      }
      List<String> sortedDates = allDates.toList()..sort();

      List<TextCellValue> details = [
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
      ];
      for (var date in sortedDates) {
        String val = "";
        if (sessions?.containsKey(date) ?? false) {
          val =
              "م. ${sessions![date]!.lectureNumber} - ${sessions[date]!.lectureType}";
        } else if (date == currentSessionKey && currentLectureNumber != null) {
          val = "م. $currentLectureNumber - ${currentLectureType ?? ""}";
        }
        details.add(TextCellValue(val));
      }
      sheetObject.appendRow(details);

      List<TextCellValue> h = [
        TextCellValue("ت"),
        TextCellValue("الاسم"),
        TextCellValue("الملاحظات"),
        TextCellValue("عدد الغيابات"),
        TextCellValue("حالة الغياب"),
      ];
      for (var date in sortedDates) {
        String label = date;
        try {
          label = DateFormat('yyyy/MM/dd hh:mm a').format(DateTime.parse(date));
        } catch (e) {}
        h.add(TextCellValue(label));
      }
      sheetObject.appendRow(h);

      var active = students.where((s) => !s.isArchived).toList();
      var rs = CellStyle(
        backgroundColorHex: ExcelColor.red,
        fontColorHex: ExcelColor.white,
        bold: true,
      );

      for (int i = 0; i < active.length; i++) {
        var s = active[i];
        sheetObject.appendRow([
          IntCellValue(i + 1),
          TextCellValue(s.name),
          TextCellValue(s.notes ?? ""),
          TextCellValue(s.absenceCount.toString()),
          TextCellValue(_getAbsenceStatus(s.absenceCount)),
        ]);
        int rIdx = sheetObject.maxRows - 1;
        int cIdx = 5;
        for (var date in sortedDates) {
          if (s.history.containsKey(date)) {
            bool present = s.history[date] ?? true;
            sheetObject.updateCell(
              CellIndex.indexByColumnRow(columnIndex: cIdx, rowIndex: rIdx),
              TextCellValue(present ? "حاضر" : "غائب"),
              cellStyle: present ? null : rs,
            );
          } else {
            sheetObject.updateCell(
              CellIndex.indexByColumnRow(columnIndex: cIdx, rowIndex: rIdx),
              TextCellValue("-"),
            );
          }
          cIdx++;
        }
      }

      var amStyle = CellStyle(bold: true, backgroundColorHex: ExcelColor.amber);
      List<CellValue> sum = [
        TextCellValue("عدد الغياب الكلي:"),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
        TextCellValue(""),
      ];
      for (var date in sortedDates) {
        sum.add(
          IntCellValue(active.where((s) => s.history[date] == false).length),
        );
      }
      sheetObject.appendRow(sum);
      int sumIdx = sheetObject.maxRows - 1;
      for (int i = 0; i < sum.length; i++) {
        sheetObject.updateCell(
          CellIndex.indexByColumnRow(columnIndex: i, rowIndex: sumIdx),
          sum[i],
          cellStyle: amStyle,
        );
      }

      var b = excel.save();
      if (b == null) return;
      String fn =
          "${fileName}_Report_${DateFormat('yyyy-MM-dd').format(DateTime.now())}.xlsx";
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$fn');
      await file.writeAsBytes(b);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: 'تقرير الحضور: $fileName',
        ),
      );
    } catch (e) {
      debugPrint("Excel share error: $e");
    }
  }
}
