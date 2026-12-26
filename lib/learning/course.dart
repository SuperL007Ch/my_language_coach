import 'package:material_ui/material_ui.dart';

enum Course {
  englishGerman('en-de', 'English', 'German'),
  germanEnglish('de-en', 'German', 'English'),
  germanLatin('de-la', 'German', 'Latin'),
  latinGerman('la-de', 'Latin', 'German'),
  germanFrench('de-fr', 'German', 'French');

  const Course(this.id, this.source, this.target);
  final String id, source, target;
  bool get original => this == englishGerman;
  String get label => '$source → $target';
  String get sessionKey => original ? 'session' : 'session:$id';
  String get levelKey => original ? 'level' : 'level:$id';
  String get rotationKey => original ? 'subjectRotation' : 'rotation:$id';
  bool includes(Map row) => (row['course'] ?? 'en-de') == id;
}

class CoursePicker extends StatelessWidget {
  const CoursePicker(this.course, this.changed, {super.key});
  final Course course;
  final ValueChanged<Course>? changed;
  @override
  Widget build(BuildContext context) => InputDecorator(
    decoration: const InputDecoration(
      labelText: 'Translation direction',
      border: OutlineInputBorder(),
      isDense: true,
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<Course>(
        value: course,
        isDense: true,
        isExpanded: true,
        items: [
          for (final c in Course.values)
            DropdownMenuItem(value: c, child: Text(c.label)),
        ],
        onChanged: changed == null
            ? null
            : (c) {
                if (c != null && c != course) {
                  changed!(c);
                }
              },
      ),
    ),
  );
}
