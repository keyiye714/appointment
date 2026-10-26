import { router } from '@kit.ArkUI';
import { NetworkService, AppNotification } from '../utils/NetworkService';
import { VisitorPage } from './VisitorPage';
import { VisitorAppointments } from './VisitorAppointments';
import { HostPage } from './HostPage';
import { HostAppointments } from './HostAppointments';
import { AdminPage } from './AdminPage';
import { GatePage } from './GatePage';
import { GateRecords } from './GateRecords';

/**
 * 登录后的主壳。四种角色共用同一个底部导航栏，只有首页的内容按角色不同——
 * 学生看「谁要来找我」，访客看「我要去找谁」，门卫看核销，管理员看审批。
 * 第二个页签是各角色的「记录」：访客是我的预约，受访人是访客记录，
 * 门卫是进出记录；管理员没有这类内容，所以少一个页签。
 * 顶栏也在这里统一给，各角色页只管内容。
 */
@Entry
@Component
struct MainPage {
  @State currentIndex: number = 0;
  @State role: string = AppStorage.get<string>('userRole') || 'VISITOR';
  @State realName: string = AppStorage.get<string>('realName') || '';
  @State account: string = AppStorage.get<string>('currentVisitorName') || '';
  @State building: string = AppStorage.get<string>('dormBuilding') || '';
  @State room: string = AppStorage.get<string>('dormRoom') || '';
  @State notices: AppNotification[] = [];
  /**
   * 每次切页签 +1，传给记录页触发重新拉取。
   * 记录页的数据会被首页那个组件改动（提交预约、确认访客、核销），
   * 但两边互不认识，只能靠切页签这个时机刷一下。
   */
  @State refreshTick: number = 0;

  aboutToAppear(): void {
    this.loadNotices();
  }

  /**
   * 从子页面（审批 / 工单 / 名册…）返回时会走这里。
   * 管理员刚处理完工单，工作台的数字得跟着变，不然还显示旧值。
   * @Component 上的 onPageShow 不生效，只有 @Entry 页面才有，所以在这儿统一广播。
   */
  onPageShow(): void {
    this.refreshTick++;
  }

  async loadNotices() {
    const res = await NetworkService.getNotifications();
    if (res.ok && res.data) {
      this.notices = res.data;
    }
  }

  private roleText(): string {
    if (this.role === 'ADMIN') return '管理员';
    if (this.role === 'GUARD') return '门卫';
    if (this.role === 'HOST') return '受访人';
    return '访客';
  }

  private homeTitle(): string {
    if (this.role === 'ADMIN') return '管理后台';
    if (this.role === 'GUARD') return '门岗核销';
    if (this.role === 'HOST') return '来访确认';
    return '访客预约';
  }

  /** 只有管理员没有「记录」页签，页签索引得跟着角色算，不能写死 */
  private hasRecordTab(): boolean {
    return this.role !== 'ADMIN';
  }

  private recordTitle(): string {
    if (this.role === 'HOST') return '访客记录';
    if (this.role === 'GUARD') return '进出记录';
    return '我的预约';
  }

  private tabTitle(): string {
    if (this.currentIndex === 0) return this.homeTitle();
    if (this.hasRecordTab() && this.currentIndex === 1) return this.recordTitle();
    return this.currentIndex === (this.hasRecordTab() ? 2 : 1) ? '消息通知' : '我的';
  }

  /** 「消息」页签的下标，同样跟着角色算 */
  private noticeIndex(): number {
    return this.hasRecordTab() ? 2 : 1;
  }

  /** 后端给的是 2026-10-24T14:30:00，界面上只留到分钟 */
  private shortTime(t: string): string {
    if (!t) return '';
    return t.replace('T', ' ').substring(0, 16);
  }

  build() {
    Column() {
      // 顶栏
      Column({ space: 2 }) {
        Text(this.tabTitle()).fontSize(22).fontWeight(FontWeight.Bold).fontColor('#18181A')
        Text(this.realName + ' · ' + this.roleText()).fontSize(12).fontColor('#8E8E93')
      }
      .width('92%').alignItems(HorizontalAlign.Start).margin({ top: 44, bottom: 10 })

      Tabs({ barPosition: BarPosition.End, index: this.currentIndex }) {
        TabContent() {
          this.HomeTab()
        }.tabBar('首页')

        // 记录页签按角色换内容；管理员没这类东西，就不给这个页签
        if (this.role === 'VISITOR') {
          TabContent() {
            VisitorAppointments({ tick: this.refreshTick })
          }.tabBar('我的预约')
        } else if (this.role === 'HOST') {
          TabContent() {
            HostAppointments({ tick: this.refreshTick })
          }.tabBar('访客记录')
        } else if (this.role === 'GUARD') {
          TabContent() {
            GateRecords({ tick: this.refreshTick })
          }.tabBar('进出记录')
        }

        TabContent() {
          this.NoticeTab()
        }.tabBar('消息')

        TabContent() {
          this.ProfileTab()
        }.tabBar('我的')
      }
      .barHeight(56)
      .barMode(BarMode.Fixed)
      .scrollable(false)
      .layoutWeight(1)
      .onChange((index: number) => {
        this.currentIndex = index;
        this.refreshTick++;
        // 消息只在进页面时拉过一次，不在这儿补一下的话，
        // 别人刚发来的通知要重启 App 才看得到
        if (index === this.noticeIndex()) {
          this.loadNotices();
        }
      })
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }

  @Builder
  HomeTab() {
    if (this.role === 'ADMIN') {
      AdminPage({ tick: this.refreshTick })
    } else if (this.role === 'GUARD') {
      GatePage({ tick: this.refreshTick })
    } else if (this.role === 'HOST') {
      HostPage({ tick: this.refreshTick })
    } else {
      VisitorPage({ tick: this.refreshTick })
    }
  }

  @Builder
  NoticeTab() {
    Column() {
      if (this.notices.length === 0) {
        Column({ space: 12 }) {
          SymbolGlyph($r('sys.symbol.doc_text')).fontSize(50).fontColor(['#D1D1D6'])
          Text('暂无消息').fontColor('#8E8E93')
        }
        .width('100%').padding(40)
      } else {
        Scroll() {
          Column({ space: 12 }) {
            ForEach(this.notices, (n: AppNotification) => {
              Column({ space: 6 }) {
                Row() {
                  Text(n.title).fontSize(15).fontWeight(FontWeight.Bold).fontColor('#18181A')
                  Text(this.shortTime(n.createdAt)).fontSize(12).fontColor('#8E8E93')
                }
                .width('100%').justifyContent(FlexAlign.SpaceBetween)

                Text(n.content).fontSize(13).fontColor('#5E5E66').width('100%')
              }
              .width('100%').padding(16).backgroundColor(Color.White).borderRadius(16)
              .alignItems(HorizontalAlign.Start)
              .shadow({ radius: 6, color: '#0A000000', offsetX: 0, offsetY: 2 })
            })
          }
          .width('92%').padding({ bottom: 30 })
        }
        .width('100%').layoutWeight(1).align(Alignment.Top)
      }
    }
    .width('100%').height('100%')
  }

  @Builder
  ProfileTab() {
    Scroll() {
      Column({ space: 16 }) {
        Column({ space: 10 }) {
          SymbolGlyph($r('sys.symbol.person')).fontSize(46).fontColor(['#007DFF'])
          Text(this.realName || this.account).fontSize(20).fontWeight(FontWeight.Bold).fontColor('#18181A')
          Text(this.roleText())
            .fontSize(12).padding({ left: 12, right: 12, top: 4, bottom: 4 })
            .borderRadius(12).backgroundColor('#EAF3FF').fontColor('#007DFF')
        }
        .width('100%').padding(24).backgroundColor(Color.White).borderRadius(20)

        Column() {
          this.InfoRow('登录账号', this.account)
          Divider().color('#F1F3F5')
          this.InfoRow('角色', this.roleText())
          if (this.building) {
            Divider().color('#F1F3F5')
            this.InfoRow('楼栋 / 房间', this.building + ' ' + this.room)
          }
        }
        .width('100%').padding({ left: 16, right: 16 }).backgroundColor(Color.White).borderRadius(20)

        Button('退出登录')
          .width('100%').height(50).backgroundColor(Color.White).fontColor('#FF3B30')
          .borderRadius(24)
          .onClick(() => {
            // token 一并清掉，否则退回登录页后旧凭证还能用
            AppStorage.delete('token');
            AppStorage.delete('userRole');
            router.replaceUrl({ url: 'pages/LoginPage' });
          })
      }
      .width('92%').padding({ bottom: 30 })
    }
    .width('100%').height('100%').align(Alignment.Top)
  }

  @Builder
  InfoRow(label: string, value: string) {
    Row() {
      Text(label).fontSize(14).fontColor('#8E8E93')
      Text(value).fontSize(14).fontColor('#18181A')
    }
    .width('100%').padding({ top: 14, bottom: 14 })
    .justifyContent(FlexAlign.SpaceBetween)
  }
}
