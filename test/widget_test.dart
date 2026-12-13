import 'package:flutter_test/flutter_test.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:bin_connect/main.dart';

void main() {
  testWidgets('dashboard renders demo data', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const SmartBinApp());
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Tableau de bord'), findsWidgets);
    expect(find.text('Niveau de remplissage'), findsOneWidget);
    expect(find.text('Couvercle'), findsWidgets);
    expect(find.text('Démonstration'), findsOneWidget);
  });

  testWidgets('dashboard adapts to mobile', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const SmartBinApp());
    await tester.pump();

    expect(find.text('Tableau de bord'), findsWidgets);
    expect(find.byType(NavigationBar), findsOneWidget);
  });
}
