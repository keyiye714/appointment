import { router } from '@kit.ArkUI';
import { LoginService, LoginResult } from '../utils/LoginService';
import { NetworkService } from '../utils/NetworkService';
import { AccountStore, SavedAccount } from '../utils/AccountStore';

/**
 * 微信式切换账号页：列出的不是写死的账号，而是本机登录过的账号
 * （Preferences 持久化，谁在这台设备登录过就显示谁）。
 * 点账号直接切换；长按可删除记录；底部可退出登录、添加账号。
 */
@Entry
@Component
struct SwitchAccountPage {
  @State accounts: SavedAccount[] = [];
  @State currentAcct: string = (AppStorage.get<string>('currentVisitorName') || '');
  @State switching: boolean = false;

  aboutToAppear(): void {
    this.refreshList();
  }

  private async refreshList() {
    const ctx = this.getUIContext().getHostContext();
    if (ctx) {
      this.accounts = await AccountStore.load(ctx);
    }
  }

  /** 角色中文名 */
  private roleText(role: string): string {
    if (role === 'ADMIN') return '管理员';
    if (role === 'GUARD') return '门卫';
    if (role === 'HOST') return '受访人';
    return '访客';
  }

  /** 头像底色按角色区分 */
  private roleColor(role: string): string {
    if (role === 'ADMIN') return '#9C27B0';
    if (role === 'GUARD') return '#FF9800';
    if (role === 'HOST') return '#007DFF';
    return '#4CAF50';
  }

  /** 头像里显示的名字：姓名优先，没有就取账号首字符 */
  private avatarText(acct: SavedAccount): string {
    const base = acct.realName && acct.realName !== acct.username ? acct.realName : acct.username;
    return base.substring(0, 1);
  }

  build() {
    Column() {
      // 顶部标题栏
      Row() {
        Text('<')
          .fontSize(22)
          .fontColor('#18181A')
          .width(44)
          .height(44)
          .textAlign(TextAlign.Center)
          .onClick(() => router.back())

        Text('切换账号')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor('#18181A')
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: 8, right: 16, top: 12, bottom: 12 })

      Column({ space: 14 }) {
        ForEach(this.accounts, (acct: SavedAccount) => {
          Row({ space: 14 }) {
            Text(this.avatarText(acct))
              .width(52)
              .height(52)
              .borderRadius(26)
              .backgroundColor(this.roleColor(acct.role))
              .fontColor(Color.White)
              .fontSize(22)
              .textAlign(TextAlign.Center)

            Column({ space: 4 }) {
              Row({ space: 8 }) {
                Text(acct.realName || acct.username)
                  .fontSize(17)
                  .fontWeight(FontWeight.Bold)
                  .fontColor('#18181A')
                if (acct.username === this.currentAcct) {
                  Text('当前')
                    .fontSize(11)
                    .fontColor('#007DFF')
                    .backgroundColor('#EEF4FF')
                    .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                    .borderRadius(9)
                }
              }
              Text(acct.username).fontSize(13).fontColor('#8E8E93')
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Text(this.roleText(acct.role))
              .fontSize(12)
              .fontColor('#5E5E66')
              .backgroundColor('#F1F3F5')
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .borderRadius(12)
          }
          .width('100%')
          .padding(16)
          .backgroundColor(Color.White)
          .borderRadius(16)
          .onClick(() => this.pick(acct))
          // 长按删除该条登录记录（当前登录的账号不允许删）
          .gesture(LongPressGesture().onAction(() => this.confirmRemove(acct)))
        }, (acct: SavedAccount) => acct.username)

        if (this.accounts.length === 0) {
          Text('暂无登录记录，先登录一次吧')
            .fontSize(14)
            .fontColor('#8E8E93')
            .padding(30)
        }

        // 添加账号：回登录页，可登录新账号（登录后自动出现在列表里）或去注册
        Row({ space: 14 }) {
          Text('+')
            .width(52)
            .height(52)
            .borderRadius(26)
            .backgroundColor('#F1F3F5')
            .fontColor('#8E8E93')
            .fontSize(26)
            .textAlign(TextAlign.Center)
          Text('添加账号').fontSize(16).fontColor('#18181A').layoutWeight(1)
        }
        .width('100%')
        .padding(16)
        .backgroundColor(Color.White)
        .borderRadius(16)
        .onClick(() => {
          router.replaceUrl({ url: 'pages/LoginPage' });
        })
      }
      .width('92%')
      .margin({ top: 20 })

      if (this.switching) {
        Text('正在切换…').fontSize(13).fontColor('#007DFF').margin({ top: 16 })
      }

      // 退出登录：登出当前账号，账号记录保留，下次仍可一键切回
      Button('退出登录')
        .width('92%')
        .height(48)
        .fontSize(15)
        .backgroundColor(Color.White)
        .fontColor('#FF3B30')
        .borderRadius(24)
        .margin({ top: 20 })
        .onClick(() => this.doLogout())
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F7F9FA')
  }

  /** 点选账号：直接用记录的密码重登，成功后重建主页面 */
  private async pick(acct: SavedAccount) {
    if (this.switching) {
      return;
    }
    this.switching = true;
    try {
      let res: LoginResult = await LoginService.login(acct.username, acct.password);
      if (res && res.status === 'success') {
        AppStorage.setOrCreate('dormBuilding', res.building || "");
        AppStorage.setOrCreate('dormRoom', res.roomNumber || "");
        AppStorage.setOrCreate('currentVisitorName', res.username || acct.username);
        AppStorage.setOrCreate('realName', res.realName || acct.realName);
        AppStorage.setOrCreate('token', res.token || "");
        AppStorage.setOrCreate('userRole', res.role || "");
        const ctx = this.getUIContext().getHostContext();
        if (ctx) {
          // 刷新记录（密码可能被改过，登录成功说明记录可用；顺便挪到最前）
          await AccountStore.save(ctx, {
            username: acct.username,
            password: acct.password,
            realName: res.realName || acct.realName,
            role: res.role || acct.role,
          } as SavedAccount);
        }
        // 整页替换回主壳：MainPage 重新 aboutToAppear，按新角色拉数据
        router.replaceUrl({ url: 'pages/MainPage' });
      } else {
        this.getUIContext().showAlertDialog({ message: res?.message || "切换失败，账号密码可能已修改" });
      }
    } catch (error) {
      this.getUIContext().showAlertDialog({ message: "网络连接失败" });
    } finally {
      this.switching = false;
    }
  }

  /** 长按删除登录记录，当前登录的账号不让删 */
  private confirmRemove(acct: SavedAccount) {
    if (acct.username === this.currentAcct) {
      this.getUIContext().showAlertDialog({ message: "当前登录的账号不能删除记录" });
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '删除账号记录',
      message: `将删除「${acct.realName || acct.username}」的登录记录，删除后需重新登录才能切换。`,
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '删除',
        fontColor: '#FF3B30',
        action: async () => {
          const ctx = this.getUIContext().getHostContext();
          if (ctx) {
            await AccountStore.remove(ctx, acct.username);
            await this.refreshList();
          }
        }
      }
    });
  }

  /** 退出登录：清登录态回登录页，历史记录保留 */
  private async doLogout() {
    await NetworkService.logout();
    AppStorage.delete('token');
    AppStorage.delete('userRole');
    router.replaceUrl({ url: 'pages/LoginPage' });
  }
}
