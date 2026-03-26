import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/attendance_provider.dart';
import '../models/stage.dart';
import 'student_details_page.dart';
import 'history_page.dart';

class HomePage extends StatelessWidget {
  // ---------------------------------------------------------------------------
  // قم بتغيير رقم الإصدار هنا مع كل تحديث
  static const String appVersion = "v1.5.0";
  // ---------------------------------------------------------------------------

  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceProvider>();
    return Scaffold(
      appBar: AppBar(
        title: Text('سجل الحضور والغياب'),
        centerTitle: true,
        leading: provider.currentStage != null
            ? IconButton(
                icon: Icon(Icons.arrow_back),
                onPressed: () {
                  context.read<AttendanceProvider>().clearCurrentStage();
                },
                tooltip: 'الرجوع للقائمة',
              )
            : null,
        actions: [
          if (provider.currentStage == null && provider.students.isEmpty)
            Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  icon: provider.isCheckingUpdates
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(Icons.notifications_none),
                  onPressed: provider.isCheckingUpdates
                      ? null
                      : () async {
                          final messenger = ScaffoldMessenger.of(context);
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text('جاري التحقق من وجود تحديثات...'),
                              duration: Duration(seconds: 1),
                            ),
                          );
                          await provider.checkForUpdates();
                          if (context.mounted &&
                              provider.stagesWithUpdates.isEmpty) {
                            messenger.showSnackBar(
                              SnackBar(content: Text('لا توجد تحديثات جديدة')),
                            );
                          } else if (context.mounted) {
                            _showUpdatesDialog(context);
                          }
                        },
                  tooltip: 'التحقق من التحديثات',
                ),
                if (provider.stagesWithUpdates.isNotEmpty)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      padding: EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: Colors.red,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      constraints: BoxConstraints(minWidth: 16, minHeight: 16),
                      child: Text(
                        '${provider.stagesWithUpdates.length}',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
          if (provider.currentStage != null) ...[
            IconButton(
              icon: Icon(Icons.add_task), // New Lecture
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: Text('محاضرة جديدة؟'),
                    content: Text('سيتم بدء تسجيل حضور جديد. هل أنت متأكد؟'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text('لا'),
                      ),
                      TextButton(
                        onPressed: () async {
                          await context
                              .read<AttendanceProvider>()
                              .startNewLecture();
                          if (context.mounted) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'تم حفظ المحاضرة السابقة وبدء محاضرة جديدة',
                                ),
                              ),
                            );
                          }
                        },
                        child: Text('نعم'),
                      ),
                    ],
                  ),
                );
              },
              tooltip: 'محاضرة جديدة',
            ),
          ],

          if (provider.currentStage != null) ...[
            IconButton(
              icon: Icon(Icons.download),
              onPressed: () async {
                String? filePath = await context
                    .read<AttendanceProvider>()
                    .exportAttendanceReport();
                if (context.mounted &&
                    filePath != null &&
                    filePath != "CANCELLED") {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('تم حفظ التقرير بنجاح ✅\n$filePath'),
                      backgroundColor: Colors.green,
                      duration: Duration(seconds: 4),
                    ),
                  );
                } else if (context.mounted && filePath == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('فشل حفظ التقرير ❌'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
                // If "CANCELLED", we do nothing.
              },
              tooltip: 'حفظ التقرير',
            ),
            IconButton(
              icon: Icon(Icons.share),
              onPressed: () async {
                await context
                    .read<AttendanceProvider>()
                    .shareAttendanceReport();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('تم فتح نافذة المشاركة 📤'),
                      backgroundColor: Colors.blue,
                    ),
                  );
                }
              },
              tooltip: 'مشاركة التقرير',
            ),
            IconButton(
              icon: Icon(Icons.history),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => HistoryPage()),
                );
              },
              tooltip: 'سجل المحاضرات',
            ),
          ],
        ],
      ),
      body: Consumer<AttendanceProvider>(
        builder: (context, provider, child) {
          if (provider.isLoading) {
            return Center(child: CircularProgressIndicator());
          }

          // Case 1: No Stage Selected -> Show Selection Screen
          if (provider.currentStage == null && provider.students.isEmpty) {
            return Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'جامعة الامام جعفر الصادق (ع) الاهلية/فرع ذي قار',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.indigo[800],
                      ),
                    ),
                    SizedBox(height: 5),
                    Text(
                      'الكلية التقنية الهندسية',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        color: Colors.indigo[600],
                      ),
                    ),
                    Text(
                      'قسم هندسة تقنيات الحاسوب',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: Colors.indigo[600],
                      ),
                    ),
                    SizedBox(height: 5),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'قوائم الطلبة',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: const Color.fromARGB(255, 239, 7, 7),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: 5),
                    // Stages List - Grouped by Year
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Column(
                        children: [
                          _buildYearSection('المرحلة الأولى', Colors.indigo, [
                            _buildStageButton(
                              context,
                              'صباحي',
                              provider.stages[0],
                              Colors.indigo,
                            ),
                            _buildStageButton(
                              context,
                              'مسائي',
                              provider.stages[1],
                              Colors.indigo,
                            ),
                          ]),
                          _buildYearSection('المرحلة الثانية', Colors.teal, [
                            _buildStageButton(
                              context,
                              'صباحي',
                              provider.stages[2],
                              Colors.teal,
                            ),
                            _buildStageButton(
                              context,
                              'مسائي',
                              provider.stages[3],
                              Colors.teal,
                            ),
                          ]),
                          _buildYearSection('المرحلة الثالثة', Colors.blue, [
                            _buildStageButton(
                              context,
                              'صباحي',
                              provider.stages[4],
                              Colors.blue,
                            ),
                            _buildStageButton(
                              context,
                              'مسائي (A)',
                              provider.stages[5],
                              Colors.blue,
                            ),
                            _buildStageButton(
                              context,
                              'مسائي (B)',
                              provider.stages[6],
                              Colors.blue,
                            ),
                          ]),
                          _buildYearSection(
                            'المرحلة الرابعة',
                            Colors.blueGrey,
                            [
                              _buildStageButton(
                                context,
                                'صباحي',
                                provider.stages[7],
                                Colors.blueGrey,
                              ),
                              _buildStageButton(
                                context,
                                'مسائي',
                                provider.stages[8],
                                Colors.blueGrey,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    SizedBox(height: 8),
                    Divider(thickness: 1, indent: 40, endIndent: 40),
                    SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _showSettingsDialog(context),
                              icon: Icon(Icons.settings),
                              label: Text("الإعدادات"),
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.symmetric(vertical: 15),
                                backgroundColor: Colors.blueGrey.shade50,
                                foregroundColor: Colors.blueGrey.shade800,
                                side: BorderSide(
                                  color: Colors.blueGrey.shade200,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                showDialog(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: Text('حول التطبيق'),
                                    content: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'تطبيق لإدارة سجلات الحضور والغياب.',
                                        ),
                                        SizedBox(height: 20),
                                        Text(
                                          'إعداد:\nم.د علي عباس عبود',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ],
                                    ),
                                    actions: [
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          Text(
                                            "الإصدار: $appVersion",
                                            style: TextStyle(
                                              color: Colors.grey,
                                              fontSize: 14,
                                            ),
                                          ),
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(context),
                                            child: Text('إغلاق'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              },
                              icon: Icon(Icons.info_outline),
                              label: Text("حول التطبيق"),
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.symmetric(vertical: 15),
                                backgroundColor: Colors.white,
                                foregroundColor: Colors.blueGrey.shade700,
                                side: BorderSide(
                                  color: Colors.blueGrey.shade100,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 30),
                  ],
                ),
              ),
            );
          }

          // Case 2: Stage Selected or File Loaded -> Show Student List
          return Column(
            children: [
              // Stage, Subject, Lecture and Date Display
              Container(
                width: double.infinity,
                color: Colors.blue.shade50,
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                child: Column(
                  children: [
                    if (provider.currentStage != null ||
                        provider.loadedFileName != null)
                      Column(
                        children: [
                          // 1. Stage and Subject in One Row
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Text(
                                  provider.currentStage?.name ??
                                      provider.loadedFileName ??
                                      "",
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.deepPurple,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (provider.subjectName.isNotEmpty) ...[
                                Text(
                                  " - ",
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey,
                                  ),
                                ),
                                Flexible(
                                  child: Text(
                                    provider.subjectName,
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.indigo,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          SizedBox(height: 6),

                          // 2. Lecture Number and Type
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade100,
                              borderRadius: BorderRadius.circular(25),
                              border: Border.all(color: Colors.amber.shade800),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black12,
                                  blurRadius: 4,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  "محاضرة رقم: ${provider.currentLectureNumber}",
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black87,
                                  ),
                                ),
                                Container(
                                  height: 20,
                                  width: 1.5,
                                  color: Colors.amber.shade800,
                                  margin: EdgeInsets.symmetric(horizontal: 12),
                                ),
                                DropdownButton<String>(
                                  value: provider.currentLectureType,
                                  items: ['نظري', 'عملي']
                                      .map(
                                        (type) => DropdownMenuItem<String>(
                                          value: type,
                                          child: Text(
                                            type,
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.brown.shade800,
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      provider.updateLectureType(val);
                                    }
                                  },
                                  icon: Icon(
                                    Icons.keyboard_arrow_down,
                                    size: 18,
                                    color: Colors.brown.shade800,
                                  ),
                                  dropdownColor: Colors.amber.shade50,
                                  underline: SizedBox(),
                                  isDense: true,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    SizedBox(height: 6),

                    // 3. Date Display (Time Removed)
                    Text(
                      provider.currentSessionKey != null
                          ? provider.getFormattedDate(
                              provider.currentSessionKey!,
                            )
                          : DateFormat(
                              'EEEE, d MMMM yyyy',
                              'ar',
                            ).format(DateTime.now()),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: provider.currentSessionKey != null
                            ? Colors.red.shade700
                            : Colors.blue.shade800,
                      ),
                    ),
                  ],
                ),
              ),

              // Dynamic Session Banner
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                decoration: BoxDecoration(
                  color: provider.isSessionActive
                      ? Colors.green.shade100
                      : Colors.orange.shade100,
                  border: Border(
                    bottom: BorderSide(
                      color: provider.isSessionActive
                          ? Colors.green.shade300
                          : Colors.orange.shade300,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      provider.isSessionActive
                          ? Icons.check_circle_outline
                          : Icons.lock_outline,
                      size: 18,
                      color: provider.isSessionActive
                          ? Colors.green.shade800
                          : Colors.orange.shade800,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        provider.isSessionActive
                            ? 'جلسة نشطة: محاضرة ${provider.currentLectureNumber} - ${provider.currentLectureType}'
                            : 'الحضور مقفل',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: provider.isSessionActive
                              ? Colors.green.shade900
                              : Colors.orange.shade900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'عدد الطلبة: ${provider.activeStudents.length}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'الحضور: ${provider.activeStudents.where((s) => s.isPresent).length}',
                      style: TextStyle(
                        fontSize: 18,
                        color: Colors.green,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'الغياب: ${provider.activeStudents.where((s) => !s.isPresent).length}',
                      style: TextStyle(
                        fontSize: 18,
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Opacity(
                  opacity: provider.isSessionActive ? 1.0 : 0.6,
                  child: ListView.builder(
                    padding: EdgeInsets.only(bottom: 80), // Avoid FAB overlap
                    itemCount: provider.activeStudents.length,
                    itemBuilder: (context, index) {
                      final student = provider.activeStudents[index];

                      return ListTile(
                        enabled: provider.isSessionActive,
                        leading: CircleAvatar(child: Text('${index + 1}')),
                        title: Text(
                          student.name,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            decoration: student.isArchived
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (student.notes != null &&
                                student.notes!.isNotEmpty)
                              Text(
                                student.notes!,
                                style: TextStyle(
                                  color: Colors.blueGrey,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            Text(
                              "✅ حضور: ${student.presenceCount}  ❌ غياب: ${student.absenceCount}",
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[700],
                              ),
                            ),
                          ],
                        ),
                        trailing: Switch(
                          value: student.isPresent,
                          activeThumbColor: Colors.green,
                          inactiveThumbColor: Colors.red,
                          activeTrackColor: Colors.green.shade200,
                          inactiveTrackColor: Colors.red.shade200,
                          onChanged: provider.isSessionActive
                              ? (val) {
                                  provider.toggleAttendance(student.name);
                                }
                              : null,
                        ),
                        onTap: provider.isSessionActive
                            ? () {
                                provider.toggleAttendance(student.name);
                              }
                            : () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        StudentDetailsPage(student: student),
                                  ),
                                );
                              },
                      );
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: provider.currentStage != null
          ? BottomAppBar(
              height: 60,
              padding: EdgeInsets.zero,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // Mark All Present
                  IconButton(
                    icon: Icon(
                      Icons.checklist_rtl,
                      color: Colors.green[700],
                      size: 30,
                    ),
                    onPressed: provider.isSessionActive
                        ? () => _showMarkAllConfirmDialog(context, true)
                        : null,
                    tooltip: 'تسجيل حضور للجميع',
                  ),

                  // Save Changes (Center)
                  Container(width: 1, height: 24, color: Colors.grey.shade300),
                  ElevatedButton.icon(
                    onPressed: () async {
                      await context.read<AttendanceProvider>().manualSave();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('تم حفظ البيانات بنجاح ✅'),
                            backgroundColor: Colors.green,
                          ),
                        );
                      }
                    },
                    icon: Icon(Icons.save),
                    label: Text("حفظ"),
                    style: ElevatedButton.styleFrom(
                      elevation: 0,
                      backgroundColor: Colors.transparent,
                      foregroundColor: Colors.blue[800],
                      shadowColor: Colors.transparent,
                    ),
                  ),
                  Container(width: 1, height: 24, color: Colors.grey.shade300),

                  // Mark All Absent
                  IconButton(
                    icon: Icon(
                      Icons.person_off,
                      color: Colors.red[700],
                      size: 30,
                    ),
                    onPressed: provider.isSessionActive
                        ? () => _showMarkAllConfirmDialog(context, false)
                        : null,
                    tooltip: 'تسجيل غياب للجميع',
                  ),
                ],
              ),
            )
          : null,
    );
  }

  void _showSettingsDialog(BuildContext context) {
    final provider = context.read<AttendanceProvider>();
    final nameController = TextEditingController(text: provider.lecturerName);
    final titleController = TextEditingController(text: provider.academicTitle);

    // Create controllers for each stage's subject
    Map<String, TextEditingController> subjectControllers = {};
    for (var stage in provider.stages) {
      String subjectText = provider.getSubjectForStage(stage.id);
      subjectControllers[stage.id] = TextEditingController(text: subjectText);
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('الإعدادات'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Lecturer info section
              Text(
                'معلومات التدريسي',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.indigo[700],
                ),
              ),
              SizedBox(height: 10),
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'اسم التدريسي',
                  border: OutlineInputBorder(),
                ),
              ),
              SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value:
                    provider.academicTitle.isEmpty ||
                        ![
                          'م.م',
                          'م',
                          'م.د',
                          'أ.م.د',
                          'أ.د',
                          'م.ب',
                        ].contains(provider.academicTitle)
                    ? 'م.م'
                    : provider.academicTitle,
                decoration: InputDecoration(
                  labelText: 'اللقب العلمي',
                  border: OutlineInputBorder(),
                ),
                items: ['م.م', 'م', 'م.د', 'أ.م.د', 'أ.د', 'م.ب']
                    .map(
                      (label) =>
                          DropdownMenuItem(value: label, child: Text(label)),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    titleController.text = value;
                  }
                },
              ),
              SizedBox(height: 20),
              Divider(),
              SizedBox(height: 10),

              // Subjects per stage section
              Text(
                'المواد التي اقوم بتدرسها',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.indigo[700],
                ),
              ),
              SizedBox(height: 10),

              // Grouped Stages by Year
              _buildYearGroupSettings(
                'المرحلة الأولى',
                provider.stages.sublist(0, 2),
                subjectControllers,
              ),
              _buildYearGroupSettings(
                'المرحلة الثانية',
                provider.stages.sublist(2, 4),
                subjectControllers,
              ),
              _buildYearGroupSettings(
                'المرحلة الثالثة',
                provider.stages.sublist(4, 7),
                subjectControllers,
              ),
              _buildYearGroupSettings(
                'المرحلة الرابعة',
                provider.stages.sublist(7, 9),
                subjectControllers,
              ),
              SizedBox(height: 10),
              Divider(),
              SizedBox(height: 10),
              Text(
                'مزامنة البيانات',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.indigo[700],
                ),
              ),
              SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    Navigator.pop(context);
                    final messenger = ScaffoldMessenger.of(context);
                    messenger.showSnackBar(
                      SnackBar(content: Text('جاري تحديث جميع الجداول...')),
                    );
                    await provider.syncAllStages();
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text('تم تحديث جميع البيانات بنجاح ✅'),
                        backgroundColor: Colors.green,
                      ),
                    );
                  },
                  icon: Icon(Icons.sync),
                  label: Text('تحديث قوائم حضور الطلبة'),
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    foregroundColor: Colors.indigo,
                    side: BorderSide(color: Colors.indigo),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('إلغاء'),
          ),
          TextButton(
            onPressed: () {
              // Save lecturer info
              provider.updateLecturerInfo(
                nameController.text,
                titleController.text,
              );

              // Save subjects for all stages
              for (var stage in provider.stages) {
                provider.updateSubjectForStage(
                  stage.id,
                  subjectControllers[stage.id]!.text,
                );
              }

              Navigator.pop(context);
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text('تم حفظ الإعدادات ✅')));
            },
            child: Text('حفظ'),
          ),
        ],
      ),
    );
  }

  void _showMarkAllConfirmDialog(BuildContext context, bool present) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(present ? 'حضور الجميع؟' : 'غياب الجميع؟'),
        content: Text(
          present
              ? 'سيتم تغيير حالة جميع الطلبة إلى (حضور). هل أنت متأكد؟'
              : 'سيتم تغيير حالة جميع الطلبة إلى (غياب). هل أنت متأكد؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('إلغاء'),
          ),
          TextButton(
            onPressed: () {
              final provider = context.read<AttendanceProvider>();
              if (present) {
                provider.markAllPresent();
              } else {
                provider.markAllAbsent();
              }
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    present
                        ? 'تم تسجيل حضور الجميع ✅'
                        : 'تم تسجيل غياب الجميع ❌',
                  ),
                  backgroundColor: present ? Colors.green : Colors.red,
                ),
              );
            },
            child: Text('نعم'),
          ),
        ],
      ),
    );
  }

  void _showUpdatesDialog(BuildContext context) {
    final provider = context.read<AttendanceProvider>();
    final stagesWithUpdates = provider.stages
        .where((s) => provider.stagesWithUpdates.contains(s.id))
        .toList();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.system_update, color: Colors.indigo),
            SizedBox(width: 8),
            Text('تحديثات متاحة'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('تم اكتشاف تغييرات في الشيتات للمراحل التالية:'),
            SizedBox(height: 12),
            ...stagesWithUpdates.map(
              (s) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: Row(
                  children: [
                    Icon(
                      Icons.fiber_manual_record,
                      size: 12,
                      color: Colors.orange,
                    ),
                    SizedBox(width: 8),
                    Text(s.name, style: TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ),
            SizedBox(height: 16),
            Text(
              'هل تريد تحديث جميع البيانات الآن؟',
              style: TextStyle(fontStyle: FontStyle.italic),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('لاحقاً'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              final messenger = ScaffoldMessenger.of(context);
              messenger.showSnackBar(
                SnackBar(content: Text('جاري تحديث البيانات...')),
              );
              await provider.syncAllStages();
              messenger.showSnackBar(
                SnackBar(
                  content: Text('تم تحديث جميع التغييرات بنجاح ✅'),
                  backgroundColor: Colors.green,
                ),
              );
            },
            child: Text('تحديث الكل'),
          ),
        ],
      ),
    );
  }

  Widget _buildYearGroupSettings(
    String yearTitle,
    List<Stage> stages,
    Map<String, TextEditingController> subjectControllers,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: Text(
            yearTitle,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Colors.blueGrey[700],
            ),
          ),
        ),
        ...stages.map((stage) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8.0, left: 12.0),
            child: TextField(
              controller: subjectControllers[stage.id],
              decoration: InputDecoration(
                labelText: stage.name,
                border: OutlineInputBorder(),
                isDense: true,
                prefixIcon: Icon(Icons.book, size: 18),
              ),
            ),
          );
        }),
        SizedBox(height: 8),
      ],
    );
  }

  Widget _buildYearSection(
    String title,
    MaterialColor themeColor,
    List<Widget> buttons,
  ) {
    return Container(
      margin: EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 5, color: themeColor),
              Expanded(
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        vertical: 4,
                        horizontal: 16,
                      ),
                      decoration: BoxDecoration(
                        color: themeColor.withOpacity(0.02),
                      ),
                      child: Text(
                        title,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: themeColor.shade900,
                        ),
                      ),
                    ),
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: Colors.grey.shade50,
                    ),
                    Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 16,
                      ),
                      child: Row(
                        children: [
                          for (int i = 0; i < buttons.length; i++) ...[
                            Expanded(child: buttons[i]),
                            if (i < buttons.length - 1) SizedBox(width: 10),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStageButton(
    BuildContext context,
    String label,
    Stage stage,
    MaterialColor themeColor,
  ) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        padding: EdgeInsets.symmetric(vertical: 8),
        elevation: 0,
        backgroundColor: themeColor.shade50.withOpacity(0.3),
        foregroundColor: themeColor.shade900,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: themeColor.withOpacity(0.12)),
        ),
      ),
      onPressed: () {
        context.read<AttendanceProvider>().selectStage(stage);
      },
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
      ),
    );
  }
}
