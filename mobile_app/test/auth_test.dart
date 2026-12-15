import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cardio_xai_mobile/screens/auth_screen.dart';
import 'package:cardio_xai_mobile/screens/profile_screen.dart';
import 'package:cardio_xai_mobile/services/api_service.dart';

void main() {
  group('ApiService Authentication Tests', () {
    test('1. Đăng nhập tài khoản chưa đăng ký sẽ bị từ chối kèm thông báo rõ ràng', () async {
      try {
        await ApiService.login(
          identifier: 'chuadangky@gmail.com',
          password: 'password123',
          customHost: 'http://127.0.0.1:59999', // Port không có server để test offline/local fallback
        );
        fail('Lẽ ra phải ném Exception từ chối tài khoản chưa đăng ký');
      } catch (e) {
        expect(e.toString(), contains('Tài khoản chưa được đăng ký trong hệ thống'));
      }
    });

    test('2. Đăng ký tài khoản mới bằng Số điện thoại thành công', () async {
      final res = await ApiService.register(
        phone: '0912345678',
        password: 'securepassword123',
        fullName: 'Nguyễn Văn Minh',
        role: 'patient',
        customHost: 'http://127.0.0.1:59999',
      );
      expect(res['status'], 'success');
      expect(res['user']['phone'], '0912345678');
      expect(res['user']['full_name'], 'Nguyễn Văn Minh');
    });

    test('3. Đăng ký lại cùng Số điện thoại sẽ bị từ chối do trùng lặp', () async {
      try {
        await ApiService.register(
          phone: '0912345678',
          password: 'differentpassword',
          fullName: 'Người Trùng SĐT',
          role: 'patient',
          customHost: 'http://127.0.0.1:59999',
        );
        fail('Lẽ ra phải ném Exception từ chối số điện thoại đã tồn tại');
      } catch (e) {
        expect(e.toString(), contains('Số điện thoại này đã được đăng ký trong hệ thống'));
      }
    });

    test('4. Đăng nhập đúng SĐT nhưng SAI mật khẩu sẽ bị từ chối', () async {
      try {
        await ApiService.login(
          identifier: '0912345678',
          password: 'saimatkhau',
          customHost: 'http://127.0.0.1:59999',
        );
        fail('Lẽ ra phải ném Exception từ chối sai mật khẩu');
      } catch (e) {
        expect(e.toString(), contains('Mật khẩu không chính xác'));
      }
    });

    test('5. Đăng nhập đúng SĐT và ĐÚNG mật khẩu thành công', () async {
      final res = await ApiService.login(
        identifier: '0912345678',
        password: 'securepassword123',
        customHost: 'http://127.0.0.1:59999',
      );
      expect(res['status'], 'success');
      expect(res['user']['phone'], '0912345678');
    });

    test('6. Đăng ký tài khoản Bác sĩ bằng Email thành công', () async {
      final res = await ApiService.register(
        email: 'dr.tran@hospital.vn',
        password: 'doctorpassword123',
        fullName: 'BS. Trần Văn Hùng',
        role: 'doctor',
        customHost: 'http://127.0.0.1:59999',
      );
      expect(res['status'], 'success');
      expect(res['user']['email'], 'dr.tran@hospital.vn');
      expect(res['user']['role'], 'doctor');
    });

    test('7. Đăng ký lại cùng Email sẽ bị từ chối do trùng lặp', () async {
      try {
        await ApiService.register(
          email: 'dr.tran@hospital.vn',
          password: 'anotherpassword',
          fullName: 'Trùng Email',
          role: 'doctor',
          customHost: 'http://127.0.0.1:59999',
        );
        fail('Lẽ ra phải ném Exception từ chối email đã tồn tại');
      } catch (e) {
        expect(e.toString(), contains('Email này đã được đăng ký trong hệ thống'));
      }
    });

    test('8. Tài khoản Bệnh nhân KHÔNG thể đăng nhập bên cổng Bác sĩ', () async {
      try {
        await ApiService.login(
          identifier: '0912345678',
          password: 'securepassword123',
          role: 'doctor',
          customHost: 'http://127.0.0.1:59999',
        );
        fail('Lẽ ra phải ném Exception từ chối đăng nhập chéo vai trò');
      } catch (e) {
        expect(e.toString(), contains('Bệnh nhân, không thể đăng nhập bên cổng Bác sĩ'));
      }
    });

    test('9. Tài khoản Bác sĩ KHÔNG thể đăng nhập bên cổng Bệnh nhân', () async {
      try {
        await ApiService.login(
          identifier: 'dr.tran@hospital.vn',
          password: 'doctorpassword123',
          role: 'patient',
          customHost: 'http://127.0.0.1:59999',
        );
        fail('Lẽ ra phải ném Exception từ chối đăng nhập chéo vai trò');
      } catch (e) {
        expect(e.toString(), contains('Bác sĩ, không thể đăng nhập bên cổng Bệnh nhân'));
      }
    });
  });

  group('AuthScreen Widget Tests', () {
    testWidgets('Tất cả các ô nhập liệu hoàn toàn TRỐNG và hiển thị gợi ý (hint text)', (WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        home: AuthScreen(apiHost: 'http://127.0.0.1:8000', onAuthSuccess: (_) {}),
      ));

      // Kiểm tra ô nhập trống hoàn toàn
      final textFormFields = find.byType(TextFormField);
      expect(textFormFields, findsNWidgets(2)); // Email & Mật khẩu ở chế độ đăng nhập mặc định

      for (final fieldFinder in textFormFields.evaluate()) {
        final formField = fieldFinder.widget as TextFormField;
        expect(formField.controller?.text, isEmpty);
      }

      // Kiểm tra banner thương hiệu chỉ hiển thị HealthCare
      expect(find.text('HealthCare'), findsOneWidget);

      // Không còn nút chọn Số điện thoại, chỉ dùng Email
      expect(find.text('Dùng số điện thoại'), findsNothing);
      expect(find.text('Địa chỉ email'), findsOneWidget);

      // Kiểm tra có nút chọn vai trò
      expect(find.text('Bệnh nhân'), findsOneWidget);
      expect(find.text('Bác sĩ'), findsOneWidget);
    });

    testWidgets('Kiểm tra từ chối bỏ trống trường khi submit', (WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        home: AuthScreen(apiHost: 'http://127.0.0.1:8000', onAuthSuccess: (_) {}),
      ));

      // Bấm nút Đăng nhập khi các ô rỗng
      await tester.tap(find.text('Đăng nhập bệnh nhân'));
      await tester.pumpAndSettle();

      // Phải báo lỗi validation
      expect(find.text('Vui lòng nhập địa chỉ email'), findsOneWidget);
      expect(find.text('Vui lòng nhập mật khẩu'), findsOneWidget);
    });

    testWidgets('ProfileScreen không cho phép chuyển đổi vai trò ngang giữa Bệnh nhân và Bác sĩ', (WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        home: ProfileScreen(
          user: const {
            'full_name': 'Nguyễn Văn A',
            'email': 'a@gmail.com',
            'role': 'patient',
          },
          apiHost: 'http://127.0.0.1:8000',
          onLogout: () {},
        ),
      ));

      expect(find.text('Chuyển đổi giao diện vai trò'), findsNothing);
      expect(find.text('Sang bác sĩ'), findsNothing);
      expect(find.text('Sang bệnh nhân'), findsNothing);
      expect(find.text('Đăng xuất khỏi thiết bị'), findsOneWidget);
    });
  });
}
