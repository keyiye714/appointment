import { router } from '@kit.ArkUI';
import { LoginService, LoginResult } from '../utils/LoginService';
import { AccountStore, SavedAccount } from '../utils/AccountStore';

@Entry
@Component
struct LoginPage {
  // 学号、手机号或用户名，三种都能登，后端自己去匹配
  @State account: string = '';
  // 定义密码状态变量，与输入框绑定
  @State password: string = '';
  // 定义登录中状态，用于控制按钮点击禁用状态
  @State isLoggingIn: boolean = false;

  /** 登录主流程：校验必填 → 调登录接口 → 存全局状态 → 进主页面 */
  async doLogin() {
    if (this.isLoggingIn) {
      return;
    }
    // 登录前校验账号密码是否为空
    if (!this.account || !this.password) {
      this.getUIContext().showAlertDialog({ message: "请输入账号和密码" });
      return;
    }

    // 设置登录中状态并调用登录服务
    this.isLoggingIn = true;
    try {
      let res: LoginResult = await LoginService.login(this.account, this.password);

      // 检查后端返回的登录结果
      if (res && res.status === "success") {
        // 将用户信息保存到全局存储 AppStorage
        AppStorage.setOrCreate('dormBuilding', res.building || "");
        AppStorage.setOrCreate('dormRoom', res.roomNumber || "");
        AppStorage.setOrCreate('currentVisitorName', res.username || this.account);
        AppStorage.setOrCreate('realName', res.realName || this.account);
        // 登录成功后端签发的 token，后续所有请求靠它鉴权
        AppStorage.setOrCreate('token', res.token || "");

        // 将用户角色存入全局存储，供后续页面进行权限判断
        AppStorage.setOrCreate('userRole', res.role || "");

        // 记进本机登录历史，供「切换账号」页展示与一键切回
        const ctx = this.getUIContext().getHostContext();
        if (ctx) {
          await AccountStore.save(ctx, {
            username: res.username || this.account,
            password: this.password,
            realName: res.realName || this.account,
            role: res.role || ""
          } as SavedAccount);
        }

        // 四种角色共用同一个带底部导航栏的外壳，首页内容按角色渲染
        router.replaceUrl({ url: 'pages/MainPage' });
      } else {
        // 登录失败提示
        this.getUIContext().showAlertDialog({ message: res?.message || "登录失败" });
      }
    } catch (error) {
      // 捕获网络异常
      this.getUIContext().showAlertDialog({ message: "网络连接失败" });
    } finally {
      // 重置登录状态
      this.isLoggingIn = false;
    }
  }

  build() {
    Column() {
      // 1. 顶部Logo区域
      Column({ space: 12 }) {
        // 显示顶部图标
        SymbolGlyph($r('sys.symbol.house_fill'))
          .fontSize(48)
          .fontColor(['#007DFF'])
          .margin({ bottom: 8 })

        // 显示系统标题
        Text("校园访客系统")
          .fontSize(28)
          .fontWeight(FontWeight.Bold)
          .fontColor('#18181A')
      }
      .margin({ top: 60, bottom: 40 })

      // 2. 登录卡片
      Column({ space: 20 }) {
        // 账号输入行
        Row({ space: 12 }) {
          SymbolGlyph($r('sys.symbol.person'))
            .fontSize(20)
            .fontColor(['#888888'])

          // 学生填学号，访客填手机号，管理员和门卫填用户名
          TextInput({ placeholder: "学号 / 手机号", text: this.account })
            .enableAutoFill(false)
            .onChange((val: string) => { this.account = val })
            .layoutWeight(1)
            .backgroundColor(Color.Transparent)
            .padding(0)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .backgroundColor('#F7F7F7')
        .borderRadius(12)

        // 密码输入行
        Row({ space: 12 }) {
          SymbolGlyph($r('sys.symbol.key'))
            .fontSize(20)
            .fontColor(['#888888'])

          // 密码输入框，设置为 Password 类型，绑定 password 状态变量
          TextInput({ placeholder: "请输入密码", text: this.password })
            .type(InputType.Password)
            .enableAutoFill(false)
            .onChange((val: string) => { this.password = val })
            .layoutWeight(1)
            .backgroundColor(Color.Transparent)
            .padding(0)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 12, bottom: 12 })
        .backgroundColor('#F7F7F7')
        .borderRadius(12)

        // 登录按钮，根据 isLoggingIn 状态显示不同文案并控制交互
        Button(this.isLoggingIn ? "登录中..." : "登录")
          .width('100%')
          .height(50)
          .backgroundColor('#007DFF')
          .borderRadius(24)
          .enabled(!this.isLoggingIn)
          .onClick(() => {
            this.doLogin();
          })
      }
      .width('92%')
      .padding(24)
      .backgroundColor(Color.White)
      .borderRadius(20)
      .shadow({ radius: 10, color: '#0A000000', offsetX: 0, offsetY: 4 })

      // 3. 注册入口跳转
      Button("没有账号？去注册")
        .width('92%')
        .backgroundColor(Color.Transparent)
        .fontColor('#007DFF')
        .margin({ top: 20 })
        .onClick(() => {
          // 跳转至注册页面
          router.pushUrl({ url: 'pages/RegisterPage' });
        })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F7F9FA')
  }
}