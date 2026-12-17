import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_gallery_app/main.dart';
import 'package:image_gallery_app/screens/permission_screen.dart';
import 'package:image_gallery_app/widgets/date_section_header.dart';
import 'package:image_gallery_app/widgets/pinch_column_wrapper.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
      'Gallery App renders PermissionScreen when permission is not granted',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ImageGalleryApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(PermissionScreen), findsOneWidget);
    expect(find.text('Access Your Photos'), findsOneWidget);
    expect(find.text('Grant Permission'), findsOneWidget);
    expect(find.text('Open Settings'), findsOneWidget);
  });

  testWidgets('DateSectionHeader displays title and count badge',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DateSectionHeader(title: 'Today', count: 14),
        ),
      ),
    );

    expect(find.text('Today'), findsOneWidget);
    expect(find.text('14'), findsOneWidget);
  });

  testWidgets('PinchColumnWrapper renders child cleanly',
      (WidgetTester tester) async {
    int columns = 3;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PinchColumnWrapper(
            columnCount: columns,
            onColumnCountChanged: (val) => columns = val,
            child: const Center(child: Text('Grid Content')),
          ),
        ),
      ),
    );

    expect(find.text('Grid Content'), findsOneWidget);
  });
}
