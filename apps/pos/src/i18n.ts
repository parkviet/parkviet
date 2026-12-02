import sharedEn from '@shared/locales/en.json'
import sharedVi from '@shared/locales/vi.json'
import { ADMIN_LOCALE_STORAGE_KEY, i18n } from '@spree/dashboard-core'
import counterEn from './counter/locales/en.json'
import counterVi from './counter/locales/vi.json'
import en from './locales/en.json'
import vi from './locales/vi.json'

const shell = {
  en: {
    posDashboard: {
      title: 'POS administration',
      signIn: 'Sign in',
      email: 'Email',
      password: 'Password',
      forgotPassword: 'Forgot password?',
      resetPassword: 'Send reset instructions',
      resetSent: 'If this account exists, password reset instructions have been sent.',
      backToLogin: 'Back to sign in',
      noStore: 'You do not have access to a store.',
      signOut: 'Sign out',
      settings: 'Settings',
      overview: 'Overview',
      forbidden: 'You do not have permission to view this page.',
      notFound: 'Page not found',
      error: 'Something went wrong. Please try again.',
      branch: 'Branch',
      noBranches: 'No available branches',
      openCounter: 'POS',
      welcomeBack: 'Welcome back',
      signInHint: 'Sign in with your administrator account to manage your stores.',
      loginFailed: 'Incorrect email or password. Please try again.',
      showPassword: 'Show password',
      hidePassword: 'Hide password',
      loginHeadline: 'Run every branch from one place',
      loginIntro: 'Set up the counters, keep the books straight and see how each branch is doing.',
      loginSecurity: 'Each account only sees the branches and screens it is allowed to.',
      forgotPasswordTitle: 'Reset your password',
      forgotPasswordIntro:
        'Enter your account email and we will send you a link to set a new password.',
      noAccountYet: 'No store yet?',
      createAccountLink: 'Create a store',
      registerTitle: 'Create your store',
      registerIntro: 'Set up an administrator account and open your store right away.',
      storeName: 'Store name',
      storeNamePlaceholder: 'e.g. Saigon Coffee',
      fullName: 'Full name',
      fullNamePlaceholder: 'e.g. Nguyen Van An',
      passwordHint: 'At least 6 characters',
      registerSubmit: 'Create store & get started',
      alreadyHaveAccount: 'Already have an account?',
      registerDisabled: 'Public registration is currently disabled on this server.',
      registerEmailTaken: 'An account with this email already exists.',
      registerPasswordTooShort: 'Password must be at least 6 characters.',
      registerRateLimited: 'Too many attempts. Please wait a few minutes and try again.',
      registerFailed: 'Could not create your store. Please check the information and try again.',
      termsPrefix: 'I have read and agree to ParkViet’s ',
      termsOfService: 'Terms of Service',
      termsAnd: ' and ',
      privacyPolicy: 'Privacy Policy',
      termsSuffix: '.',
      termsRequired: 'Please agree to the Terms of Service and Privacy Policy to continue.',
      orContinueWith: 'or',
      continueWithGoogle: 'Continue with Google',
      registerWithGoogle: 'Sign up with Google',
      googleLinkTitle: 'Link your Google account',
      googleLinkIntro:
        'An account with this email already exists. Enter your current password to confirm and link it with Google. Next time you can sign in directly with Google.',
      googleLinkSubmit: 'Confirm & link account',
      googleLinkCancel: 'Cancel',
      googleLinkWrongPassword: 'Incorrect password. Please try again.',
      googleLinkExpired:
        'Your Google linking session has expired. Please sign in with Google again.',
      googleRegisterTitle: 'Complete your store setup',
      googleRegisterIntro: 'Your Google account is verified. Enter your store name to get started.',
      googleVerifiedEmail: 'Verified with Google',
      googleError_access_denied: 'Google sign-in was cancelled.',
      googleError_account_not_found:
        'No account found for this Google email. Please contact your store administrator for access.',
      googleError_account_deactivated: 'This account has been deactivated.',
      googleError_already_linked: 'This email is already linked to a different Google account.',
      googleError_email_not_verified: 'Your Google email address is not verified.',
      googleError_invalid_state: 'Sign-in session expired or invalid. Please try again.',
      googleError_google_disabled: 'Google sign-in is not enabled on this server.',
      googleError_rate_limit_exceeded:
        'Too many attempts. Please wait a few minutes and try again.',
      googleError_default: 'Could not sign in with Google. Please try again.',
      loginTasks: {
        branches: {
          title: 'Branches & registers',
          body: 'Open branches, set up registers, printers, scales and business modules.',
        },
        catalog: {
          title: 'Menu & products',
          body: 'Choose each branch’s assortment, prices, units and print templates.',
        },
        staff: {
          title: 'Staff & roles',
          body: 'Add staff, assign roles and limit what each can do.',
        },
        sales: {
          title: 'Orders & deliveries',
          body: 'Follow orders, deliveries and electronic invoices.',
        },
        money: {
          title: 'Funds & shifts',
          body: 'Reconcile cash funds, close shifts and settle receivables.',
        },
        reports: {
          title: 'Reports & inventory',
          body: 'Track revenue, stock and traceability per branch.',
        },
      },
    },
  },
  vi: {
    posDashboard: {
      title: 'Quản trị POS',
      signIn: 'Đăng nhập',
      email: 'Email',
      password: 'Mật khẩu',
      forgotPassword: 'Quên mật khẩu?',
      resetPassword: 'Gửi hướng dẫn đặt lại mật khẩu',
      resetSent: 'Nếu tài khoản tồn tại, hướng dẫn đặt lại mật khẩu đã được gửi.',
      backToLogin: 'Quay lại đăng nhập',
      noStore: 'Bạn chưa được cấp quyền truy cập cửa hàng.',
      signOut: 'Đăng xuất',
      settings: 'Cài đặt',
      overview: 'Tổng quan',
      forbidden: 'Bạn không có quyền xem trang này.',
      notFound: 'Không tìm thấy trang',
      error: 'Đã xảy ra lỗi. Vui lòng thử lại.',
      branch: 'Chi nhánh',
      noBranches: 'Chưa có chi nhánh',
      openCounter: 'POS',
      welcomeBack: 'Chào mừng trở lại',
      signInHint: 'Đăng nhập bằng tài khoản quản trị để quản lý cửa hàng của bạn.',
      loginFailed: 'Email hoặc mật khẩu không đúng. Vui lòng thử lại.',
      showPassword: 'Hiện mật khẩu',
      hidePassword: 'Ẩn mật khẩu',
      loginHeadline: 'Vận hành mọi chi nhánh từ một nơi',
      loginIntro: 'Thiết lập quầy bán, giữ sổ sách minh bạch và theo dõi tình hình từng chi nhánh.',
      loginSecurity: 'Mỗi tài khoản chỉ thấy chi nhánh và màn hình được cấp quyền.',
      forgotPasswordTitle: 'Đặt lại mật khẩu',
      forgotPasswordIntro: 'Nhập email tài khoản, chúng tôi sẽ gửi đường dẫn để đặt mật khẩu mới.',
      noAccountYet: 'Chưa có cửa hàng?',
      createAccountLink: 'Đăng ký mở cửa hàng',
      registerTitle: 'Đăng ký mở cửa hàng',
      registerIntro: 'Tạo tài khoản quản trị và khởi tạo cửa hàng riêng để bắt đầu ngay.',
      storeName: 'Tên cửa hàng',
      storeNamePlaceholder: 'VD: Cà phê Sài Gòn',
      fullName: 'Họ và tên',
      fullNamePlaceholder: 'VD: Nguyễn Văn An',
      passwordHint: 'Tối thiểu 6 ký tự',
      registerSubmit: 'Tạo cửa hàng & bắt đầu',
      alreadyHaveAccount: 'Đã có tài khoản?',
      registerDisabled: 'Tính năng tự đăng ký hiện đang tắt trên máy chủ này.',
      registerEmailTaken: 'Email này đã được sử dụng cho một tài khoản khác.',
      registerPasswordTooShort: 'Mật khẩu cần tối thiểu 6 ký tự.',
      registerRateLimited: 'Bạn thao tác quá nhiều lần. Vui lòng thử lại sau ít phút.',
      registerFailed: 'Không thể tạo cửa hàng. Vui lòng kiểm tra lại thông tin và thử lại.',
      termsPrefix: 'Tôi đã đọc và đồng ý với ',
      termsOfService: 'Điều khoản sử dụng dịch vụ',
      termsAnd: ' và ',
      privacyPolicy: 'Chính sách bảo mật',
      termsSuffix: ' của ParkViet.',
      termsRequired:
        'Vui lòng đồng ý với Điều khoản sử dụng dịch vụ và Chính sách bảo mật để tiếp tục.',
      orContinueWith: 'hoặc',
      continueWithGoogle: 'Tiếp tục với Google',
      registerWithGoogle: 'Đăng ký với Google',
      googleLinkTitle: 'Liên kết tài khoản Google',
      googleLinkIntro:
        'Email này đã có tài khoản trên hệ thống. Nhập mật khẩu hiện tại để xác nhận và liên kết với Google. Từ lần sau bạn có thể đăng nhập trực tiếp bằng Google.',
      googleLinkSubmit: 'Xác nhận & liên kết',
      googleLinkCancel: 'Hủy',
      googleLinkWrongPassword: 'Mật khẩu không đúng. Vui lòng thử lại.',
      googleLinkExpired: 'Phiên liên kết Google đã hết hạn. Vui lòng bấm đăng nhập với Google lại.',
      googleRegisterTitle: 'Hoàn tất tạo cửa hàng',
      googleRegisterIntro:
        'Tài khoản Google của bạn đã được xác minh. Nhập tên cửa hàng để bắt đầu ngay.',
      googleVerifiedEmail: 'Đã xác minh qua Google',
      googleError_access_denied: 'Bạn đã hủy đăng nhập với Google.',
      googleError_account_not_found:
        'Không tìm thấy tài khoản nào với email Google này. Vui lòng liên hệ quản trị viên để được cấp tài khoản.',
      googleError_account_deactivated: 'Tài khoản này đã bị vô hiệu hóa.',
      googleError_already_linked: 'Email này đã được liên kết với một tài khoản Google khác.',
      googleError_email_not_verified: 'Email Google của bạn chưa được xác minh.',
      googleError_invalid_state: 'Phiên đăng nhập không hợp lệ hoặc đã hết hạn. Vui lòng thử lại.',
      googleError_google_disabled: 'Tính năng đăng nhập với Google chưa được bật trên máy chủ này.',
      googleError_rate_limit_exceeded: 'Bạn thao tác quá nhiều lần. Vui lòng thử lại sau ít phút.',
      googleError_default: 'Không thể đăng nhập với Google. Vui lòng thử lại.',
      loginTasks: {
        branches: {
          title: 'Chi nhánh & quầy',
          body: 'Mở chi nhánh, thiết lập quầy thu ngân, máy in, cân và mô hình kinh doanh.',
        },
        catalog: {
          title: 'Thực đơn & sản phẩm',
          body: 'Chọn hàng bán, giá, đơn vị tính và mẫu in cho từng chi nhánh.',
        },
        staff: {
          title: 'Nhân viên & phân quyền',
          body: 'Thêm nhân viên, gán vai trò và giới hạn quyền thao tác.',
        },
        sales: {
          title: 'Đơn hàng & giao hàng',
          body: 'Theo dõi đơn hàng, giao hàng và hoá đơn điện tử.',
        },
        money: {
          title: 'Quỹ tiền & ca làm',
          body: 'Đối soát quỹ tiền mặt, chốt ca và thu hồi công nợ.',
        },
        reports: {
          title: 'Báo cáo & tồn kho',
          body: 'Theo dõi doanh thu, tồn kho và truy xuất nguồn gốc theo chi nhánh.',
        },
      },
    },
  },
}
const shared = { en: sharedEn, vi: sharedVi }
const counter = { en: counterEn, vi: counterVi }
// Shared POS logic, counter UI, and administration texts join in both
// namespaces; deep merge keeps sections filled by more than one bundle.
for (const [code, bundle] of Object.entries({ en, vi })) {
  const lang = code as 'en' | 'vi'
  for (const ns of ['translation', 'pos']) {
    i18n.addResourceBundle(code, ns, shared[lang], true, true)
    i18n.addResourceBundle(code, ns, counter[lang], true, true)
    i18n.addResourceBundle(code, ns, bundle, true, true)
  }
  i18n.addResourceBundle(code, 'translation', shell[lang], true, true)
}

try {
  if (typeof localStorage !== 'undefined' && !localStorage.getItem(ADMIN_LOCALE_STORAGE_KEY)) {
    localStorage.setItem(ADMIN_LOCALE_STORAGE_KEY, 'vi')
  }
} catch {
  // Ignore storage restrictions.
}
if (i18n.language !== 'vi') {
  void i18n.changeLanguage('vi')
}

export { i18n }
export default i18n
