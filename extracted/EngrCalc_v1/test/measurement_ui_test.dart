import 'package:engr_calc_v1/screens/home.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('support is optional and offers a fallback without a browser', (tester) async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    MethodCall? request;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      request = call;
      return false;
    });
    await tester.pumpWidget(const MaterialApp(home: Home()));
    expect(request, isNull);
    expect(find.text('Support EngrCalc on Ko-fi'), findsNothing);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    expect(find.textContaining('All features are free'), findsOneWidget);
    await tester.tap(find.text('Support EngrCalc on Ko-fi'));
    await tester.pumpAndSettle();
    expect(request?.method, 'launch');
    expect(request?.arguments['url'], 'https://ko-fi.com/breve777');
    expect(request?.arguments['useWebView'], isFalse);
    expect(find.textContaining('ko-fi.com/breve777'), findsOneWidget);
  });

  testWidgets('explicit feet convert once and editing clears the answer', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: ConvertPage())));
    await tester.enterText(find.byType(TextField), '5 ft');
    await tester.tap(find.text('Convert'));
    await tester.pump();
    expect(find.text('60.0 in'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '6 ft');
    await tester.pump();
    expect(find.text('60.0 in'), findsNothing);
  });

  testWidgets('concrete needs thickness and accepts explicit inch lengths', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: ToolsPage())));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '120 in');
    await tester.enterText(fields.at(1), '10');
    await tester.tap(find.text('Calculate'));
    await tester.pump();
    expect(find.textContaining('Enter a value'), findsOneWidget);
    await tester.enterText(fields.at(2), '4');
    await tester.tap(find.text('Calculate'));
    await tester.pump();
    expect(find.text('1.2346 yd³'), findsOneWidget);
  });
}
