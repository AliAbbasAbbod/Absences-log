import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/attendance_provider.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('سجل المحاضرات السابقة')),
      body: Consumer<AttendanceProvider>(
        builder: (context, provider, child) {
          final dates = provider.getSessionDates();
          if (dates.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.history, size: 80, color: Colors.grey.shade300),
                  SizedBox(height: 16),
                  Text(
                    'لا توجد سجلات سابقة',
                    style: TextStyle(fontSize: 18, color: Colors.grey),
                  ),
                ],
              ),
            );
          }
          return ListView.builder(
            itemCount: dates.length,
            itemBuilder: (context, index) {
              final date = dates[index];
              return Card(
                elevation: 2,
                margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: Colors.indigo.shade100),
                ),
                child: ListTile(
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: Colors.indigo.shade50,
                    child: Icon(Icons.date_range, color: Colors.indigo),
                  ),
                  title: Text(
                    provider.getSessionName(date),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: Colors.indigo[900],
                    ),
                  ),
                  subtitle: Text(
                    provider.getFormattedDate(date),
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(Icons.edit, color: Colors.blue),
                        onPressed: () => _showEditDateDialog(context, date),
                        tooltip: 'تعديل التاريخ',
                      ),
                      IconButton(
                        icon: Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: () => _showDeleteDialog(context, date),
                        tooltip: 'حذف السجل',
                      ),
                    ],
                  ),
                  onTap: () {
                    provider.loadSession(date);
                    Navigator.pop(context); // Go back to Home
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'تم تحميل سجل ${provider.getFormattedDate(date)} للتعديل',
                        ),
                        backgroundColor: Colors.indigo,
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showEditDateDialog(BuildContext context, String oldDateKey) {
    final provider = context.read<AttendanceProvider>();
    DateTime initialDateTime = DateTime.tryParse(oldDateKey) ?? DateTime.now();
    DateTime selectedDate = DateTime(
      initialDateTime.year,
      initialDateTime.month,
      initialDateTime.day,
    );
    TimeOfDay selectedTime = TimeOfDay.fromDateTime(initialDateTime);

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text('تعديل وقت وتاريخ المحاضرة'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: Text(
                      "التاريخ: ${DateFormat('yyyy-MM-dd').format(selectedDate)}",
                    ),
                    trailing: Icon(Icons.calendar_today, color: Colors.indigo),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) {
                        setState(() => selectedDate = picked);
                      }
                    },
                  ),
                  ListTile(
                    title: Text("الوقت: ${selectedTime.format(context)}"),
                    trailing: Icon(Icons.access_time, color: Colors.indigo),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: selectedTime,
                      );
                      if (picked != null) {
                        setState(() => selectedTime = picked);
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('إلغاء'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final finalDateTime = DateTime(
                      selectedDate.year,
                      selectedDate.month,
                      selectedDate.day,
                      selectedTime.hour,
                      selectedTime.minute,
                    );
                    String newDateKey = finalDateTime.toIso8601String();

                    if (newDateKey != oldDateKey) {
                      Navigator.pop(context);
                      await provider.updateSessionDate(oldDateKey, newDateKey);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('تم تحديث التاريخ والوقت بنجاح ✅'),
                          ),
                        );
                      }
                    } else {
                      Navigator.pop(context);
                    }
                  },
                  child: Text('حفظ'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showDeleteDialog(BuildContext context, String date) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('حذف السجل؟'),
        content: Text(
          'هل أنت متأكد من حذف سجل الحضور ليوم "$date"؟\nلا يمكن التراجع عن هذا الإجراء وسيتم فقدان بيانات الحضور لهذا اليوم.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('إلغاء'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(context); // Close dialog first
              await context.read<AttendanceProvider>().deleteSession(date);

              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('تم حذف السجل بنجاح 🗑️'),
                    backgroundColor: Colors.red.shade700,
                  ),
                );
              }
            },
            child: Text('حذف'),
          ),
        ],
      ),
    );
  }
}
