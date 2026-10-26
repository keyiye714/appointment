import { router } from '@kit.ArkUI';
import { LoginService, LoginResult, RegisterParams } from '../utils/LoginService';

/**
 * 注册页。
 * 访客自由注册，手机号就是账号名；受访人（学生与教职工）必须填学号/工号 + 姓名，
 * 后端比对名册通过才放行，账号名取学号/工号，楼栋房号由系统从名册写入，本人填不了——
 * 既防冒充，也避免手填出错导致预约投递不到。
 */
@Entry
@Component
struct RegisterPage {
  @State password: string = '';
  @State realName: string = '';
  /** 手机号必填，且是访客的登录账号名 */
  @State phone: string = '';
  /** 学号 / 工号，仅受访人需要，注册后即账号名 */
  @State code: string = '';
  /** VISITOR 普通访客 / HOST 受访人 */
  @State selectedRole: string = 'VISITOR';
  @State submitting: boolean = false;

  private isHost(): boolean {
    return this.selectedRole === 'HOST';
  }

  build() {
    Column() {
      Column({ space: 12 }) {
        SymbolGlyph($r('sys.symbol.person'))
          .fontSize(48)
          .fontColor(['#007DFF'])
        Text("新用户注册")
          .fontSize(28)
          .fontWeight(FontWeight.Bold)
          .fontColor('#18181A')
      }
      .margin({ top: 50, bottom: 28 })

      Scroll() {
        Column({ space: 16 }) {
          // 角色选择
          Row({ space: 12 }) {
            SymbolGlyph($r('sys.symbol.list_bullet')).fontSize(20).fontColor(['#888888'])
            Select([{ value: '普通访客' }, { value: '受访人（学生/教职工）' }])
              .selected(this.isHost() ? 1 : 0)
              .value(this.isHost() ? '受访人（学生/教职工）' : '普通访客')
              .layoutWeight(1)
              .onSelect((index: number) => {
                const next = index === 1 ? 'HOST' : 'VISITOR';
                if (next === this.selectedRole) {
                  return;
                }
                // 只有角色真的变了才清空，避免重复选中同一项时把已填内容抹掉
                this.selectedRole = next;
                this.code = '';
              })
          }
          .width('100%').padding({ left: 16, right: 0 }).backgroundColor('#F7F7F7').borderRadius(12)

          // 受访人专属：学号 / 工号，它就是登录账号名
          if (this.isHost()) {
            this.InputRow('number', '学号 / 工号（用于名册核对）', this.code, (v: string) => this.code = v)
          }

          this.InputRow('person_fill', '真实姓名', this.realName, (v: string) => this.realName = v)
          this.InputRow('phone_fill', '手机号（登录账号）', this.phone, (v: string) => this.phone = v)
          this.InputRow('key', '设置密码', this.password, (v: string) => this.password = v, true)

          Button(this.submitting ? '提交中...' : '确认注册')
            .width('100%').height(50).backgroundColor('#007DFF').borderRadius(24)
            .enabled(!this.submitting)
            .margin({ top: 10 })
            .onClick(() => this.submit())
        }
        .width('100%').padding(24).backgroundColor(Color.White)
        .borderRadius(20).shadow({ radius: 10, color: '#0A000000', offsetX: 0, offsetY: 4 })
      }
      .width('92%').layoutWeight(1).align(Alignment.Top)

      Button("返回登录")
        .width('92%').height(50).backgroundColor('#F1F3F5').fontColor('#5E5E66')
        .borderRadius(24).margin({ top: 16, bottom: 24 })
        .onClick(() => { router.back(); })
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }

  async submit() {
    if (!this.phone || !this.password) {
      this.getUIContext().showAlertDialog({ message: "手机号和密码不能为空" });
      return;
    }
    if (this.isHost() && (!this.code || !this.realName)) {
      this.getUIContext().showAlertDialog({ message: "受访人注册需要填写真实姓名与学号/工号" });
      return;
    }

    this.submitting = true;
    try {
      const params: RegisterParams = {
        password: this.password,
        role: this.selectedRole,
        realName: this.realName,
        phone: this.phone,
        code: this.code
      };
      const res: LoginResult = await LoginService.register(params);

      if (res.status === "success") {
        this.getUIContext().showAlertDialog({
          message: "注册成功，请登录",
          confirm: { value: '确定', action: () => { router.back(); } }
        });
      } else {
        this.getUIContext().showAlertDialog({ message: res.message || "注册失败" });
      }
    } finally {
      this.submitting = false;
    }
  }

  @Builder
  InputRow(icon: string, placeholder: string, text: string, onChange: (v: string) => void, isPassword: boolean = false) {
    Row({ space: 12 }) {
      SymbolGlyph($r(`sys.symbol.${icon}`)).fontSize(20).fontColor(['#888888'])
      TextInput({ placeholder: placeholder, text: text })
        .type(isPassword ? InputType.Password : InputType.Normal)
        .onChange(onChange)
        .layoutWeight(1).backgroundColor(Color.Transparent).padding(0)
    }
    .width('100%').padding(16).backgroundColor('#F7F7F7').borderRadius(12)
  }
}
