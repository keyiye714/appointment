import { router } from '@kit.ArkUI';
import { NetworkService, AppNotification, ExceptionTicket } from '../utils/NetworkService';
import { VisitorPage } from './VisitorPage';
import { VisitorAppointmentHub } from './VisitorAppointmentHub';
import { HostPage } from './HostPage';
import { HostAppointments } from './HostAppointments';
import { AdminPage } from './AdminPage';
import { AdminWorkbench } from './AdminWorkbench';
import { GatePage } from './GatePage';
import { GateRecords } from './GateRecords';
import { Appointment } from '../models/Appointment';
import { MetricCell } from './MetricCell';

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
  /** 消息页筛选：ALL 全部 / REMINDER 只看提醒记录 */
  @State noticeFilter: string = 'ALL';
  /** 「我的」页里的修改密码表单 */
  @State changingPwd: boolean = false;
  @State oldPwd: string = '';
  @State newPwd: string = '';
  /** 「我的」页的数据概览，按角色拉不同接口 */
  @State statA: number = 0;
  @State statB: number = 0;
  @State statC: number = 0;
  /** 访客的统计是 6 个数，第二行单独放 */
  @State statD: number = 0;
  @State statE: number = 0;
  @State statF: number = 0;
  /** 管理员要显示三行 9 个数 */
  @State statG: number = 0;
  @State statH: number = 0;
  @State statI: number = 0;
  /**
   * 每次切页签 +1，传给记录页触发重新拉取。
   * 记录页的数据会被首页那个组件改动（提交预约、确认访客、核销），
   * 但两边互不认识，只能靠切页签这个时机刷一下。
   */
  @State refreshTick: number = 0;

  /** 实时刷新定时器，-1 表示没开 */
  private pollTimer: number = -1;
  /** 长轮询还在不在跑，页面销毁时置 false 让循环自己退出 */
  private waiting: boolean = false;

  aboutToAppear(): void {
    this.loadNotices();
    this.startPolling();
    this.startWaiting();
  }

  aboutToDisappear(): void {
    this.waiting = false;
    this.stopPolling();
  }

  /**
   * 消息实时推送：后端按住这个请求最多 30 秒，有人给自己写消息就立刻放行。
   * 收到信号再拉一次列表——比原来干等 10 秒快得多，也不用 WebSocket。
   * 超时（返回空数组）就直接重连，断网时间隔 3 秒重试，别空转打爆自己。
   */
  private async startWaiting() {
    this.waiting = true;
    while (this.waiting) {
      const res = await NetworkService.waitNotifications();
      if (!this.waiting) {
        break;
      }
      const list = res.ok && res.data ? res.data : [];
      if (list.length > 0) {
        await this.loadNotices();
        this.refreshTick++;
      } else if (!res.ok) {
        await new Promise<void>((resolve) => setTimeout(() => resolve(), 3000));
      }
    }
  }

  /**
   * 兜底轮询：10 秒推一次 refreshTick，让首页/记录列表跟着重拉——
   * 受访人能看到新投递的预约，访客能看到审批结果，门卫能看到新的进出记录。
   * 消息本身走上面的长轮询（startWaiting），这条只保证其它数据不会太旧。
   */
  private startPolling() {
    this.stopPolling();
    this.pollTimer = setInterval(() => {
      this.loadNotices();
      this.refreshTick++;
    }, 10000);
  }

  private stopPolling() {
    if (this.pollTimer !== -1) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  /**
   * 从子页面（审批 / 工单 / 名册…）返回时会走这里。
   * 管理员刚处理完工单，工作台的数字得跟着变，不然还显示旧值。
   * @Component 上的 onPageShow 不生效，只有 @Entry 页面才有，所以在这儿统一广播。
   */
  onPageShow(): void {
    this.pageVisible = true;
    this.refreshTick++;
    this.startPolling();
    this.popReminder();
  }

  /** 跳到子页面时停掉，别在后台白耗请求；返回时 onPageShow 再开 */
  onPageHide(): void {
    this.pageVisible = false;
    this.stopPolling();
  }

  async loadNotices() {
    const res = await NetworkService.getNotifications();
    if (res.ok && res.data) {
      this.notices = res.data;
      this.popReminder();
    }
  }

  /** 消息页当前要显示的列表：「提醒记录」只留到访提醒 */
  shownNotices(): AppNotification[] {
    if (this.noticeFilter === 'REMINDER') {
      return this.notices.filter((n: AppNotification) => n.type === 'REMINDER');
    }
    return this.notices;
  }

  /** 已经弹过的提醒 id，防止轮询反复弹同一条 */
  private poppedReminders: number[] = [];
  /** 正在显示的提醒。拆成简单类型，接口对象塞进 @State 有时不触发重绘 */
  @State showReminder: boolean = false;
  @State reminderTitle: string = '';
  @State reminderContent: string = '';
  private pendingReminder: AppNotification | null = null;
  /** 子页面盖住时不弹，回到首页再弹 */
  private pageVisible: boolean = true;

  /**
   * 到访提醒（后端 REMINDER）到了就弹窗，弹完标已读——
   * 列表里还留着这条，消息页可以当提醒记录翻。
   */
  private popReminder() {
    if (!this.pageVisible || this.showReminder) {
      return;
    }
    const hit = this.notices.find((n: AppNotification) =>
      n.type === 'REMINDER' && !n.read && this.poppedReminders.indexOf(n.id) < 0);
    if (!hit) {
      return;
    }
    console.info('[REMINDER] pop id=' + hit.id + ' title=' + hit.title);
    this.poppedReminders.push(hit.id);
    this.pendingReminder = hit;
    this.reminderTitle = hit.title;
    this.reminderContent = hit.content;
    this.showReminder = true;
  }

  /**
   * 「我的」页那三个数字。各角色能拿到的接口不一样，就地算，
   * 不为了这一块再给后端加汇总接口。
   */
  async loadProfileStats() {
    if (this.role === 'VISITOR') {
      const res = await NetworkService.getMyAppointments();
      if (res.ok && res.data) {
        const list: Appointment[] = res.data;
        const count = (s: string): number => list.filter((a: Appointment) => a.status === s).length;
        this.statA = count('PENDING_HOST');
        this.statB = count('PENDING_ADMIN');
        this.statC = count('APPROVED') + count('INSIDE');
        this.statD = count('FINISHED');
        this.statE = count('NO_SHOW');
        this.statF = count('REJECTED_HOST') + count('REJECTED_ADMIN');
      }
    } else if (this.role === 'HOST') {
      const res = await NetworkService.getHostAll();
      if (res.ok && res.data) {
        const list: Appointment[] = res.data;
        const count = (st: string): number => list.filter((a: Appointment) => a.status === st).length;
        this.statA = count('PENDING_HOST');
        this.statB = count('PENDING_ADMIN');
        this.statC = count('APPROVED');
        this.statD = count('INSIDE');
        this.statE = count('FINISHED');
        this.statF = count('REJECTED_HOST');
      }
    } else if (this.role === 'GUARD') {
      const res = await NetworkService.getGateOverview();
      if (res.ok && res.data) {
        this.statA = res.data.todayEnter;
        this.statB = res.data.todayExit;
        this.statC = res.data.insideCount;
      }
    } else {
      // 管理员：原来工作台上那 8 个概览数字全搬到这里
      const pending = await NetworkService.getAdminPending();
      this.statA = pending.ok && pending.data ? pending.data.length : 0;

      const tickets = await NetworkService.getExceptions();
      const tl: ExceptionTicket[] = tickets.ok && tickets.data ? tickets.data : [];
      this.statB = tl.filter((t: ExceptionTicket) => t.status === 'PENDING').length;

      const roster = await NetworkService.getAllRoster();
      this.statF = roster.ok && roster.data ? roster.data.length : 0;

      const areas = await NetworkService.getAllAreas();
      this.statG = areas.ok && areas.data ? areas.data.length : 0;

      const stats = await NetworkService.getAdminStats();
      if (stats.ok && stats.data) {
        const ov = stats.data.overview;
        this.statC = ov.todayAppointments;
        this.statD = ov.insideCount;
        this.statE = ov.overdueCount;
        this.statH = ov.userCount;
        this.statI = ov.blacklistCount;
      }
    }
  }

  private statLabels(): string[] {
    if (this.role === 'HOST') {
      return ['待我确认', '待管理员审批', '已通过'];
    }
    if (this.role === 'GUARD') {
      return ['今日进校', '今日离校', '校内访客'];
    }
    if (this.role === 'ADMIN') {
      return ['待审批', '异常工单', '今日预约'];
    }
    return ['待受访人确认', '待管理员审批', '可通行'];
  }

  private roleHint(): string {
    if (this.role === 'HOST') {
      return '访客提交预约后需要你先确认，确认后由管理员终审。';
    }
    if (this.role === 'GUARD') {
      return '核销访客通行码，登记进出校，上报现场异常。';
    }
    if (this.role === 'ADMIN') {
      return '负责预约终审、名册与区域维护、异常工单处理。';
    }
    return '你可以发起来访预约，预约通过后凭动态通行码进校。';
  }

  private unreadCount(): number {
    return this.notices.filter((n: AppNotification) => !n.read).length;
  }

  /** 点开即已读。后端没有未读数接口，标完直接重拉列表 */
  async markRead(n: AppNotification) {
    if (n.read) {
      return;
    }
    const res = await NetworkService.markNoticeRead(n.id);
    if (res.ok) {
      await this.loadNotices();
    }
  }

  async markAllRead() {
    const unread = this.notices.filter((n: AppNotification) => !n.read);
    for (const n of unread) {
      await NetworkService.markNoticeRead(n.id);
    }
    await this.loadNotices();
  }

  /** 手动标回未读（点一下已读的消息就变未读） */
  async markUnread(n: AppNotification) {
    const res = await NetworkService.markNoticeUnread(n.id);
    if (res.ok) {
      await this.loadNotices();
    }
  }

  async submitChangePwd() {
    if (!this.oldPwd || !this.newPwd) {
      this.getUIContext().showAlertDialog({ message: '原密码和新密码都不能为空' });
      return;
    }
    if (this.newPwd.length < 6) {
      this.getUIContext().showAlertDialog({ message: '新密码至少 6 位' });
      return;
    }
    if (this.newPwd === this.oldPwd) {
      this.getUIContext().showAlertDialog({ message: '新密码不能和原密码相同' });
      return;
    }
    const res = await NetworkService.changePassword(this.oldPwd, this.newPwd);
    if (res.ok) {
      // 后端改密后会把当前 token 吊销，本地也得清掉再回登录页
      this.oldPwd = '';
      this.newPwd = '';
      this.changingPwd = false;
      AppStorage.delete('token');
      AppStorage.delete('userRole');
      router.replaceUrl({ url: 'pages/LoginPage' });
    } else {
      this.getUIContext().showAlertDialog({ message: res.message });
    }
  }

  async doLogout() {
    await NetworkService.logout();
    AppStorage.delete('token');
    AppStorage.delete('userRole');
    router.replaceUrl({ url: 'pages/LoginPage' });
  }

  private roleText(): string {
    if (this.role === 'ADMIN') return '管理员';
    if (this.role === 'GUARD') return '门卫';
    if (this.role === 'HOST') return '受访人';
    return '访客';
  }

  /** 所有角色的首页都是公告栏，各自动作在自己的页签里 */
  private homeTitle(): string {
    return '校园公告';
  }

  /** 第二个页签：访客预约 / 受访人访客记录 / 门卫进出记录 / 管理员工作台 */
  private recordTitle(): string {
    if (this.role === 'HOST') return '访客记录';
    if (this.role === 'GUARD') return '进出记录';
    if (this.role === 'ADMIN') return '工作台';
    return '预约';
  }

  private tabTitle(): string {
    if (this.currentIndex === 0) return this.homeTitle();
    if (this.currentIndex === 1) return this.recordTitle();
    return this.currentIndex === 2 ? '消息通知' : '我的';
  }

  /** 消息页签的下标：四种角色都是第三个 */
  private noticeIndex(): number {
    return 2;
  }

  private profileIndex(): number {
    return 3;
  }

  /** 后端给的是 2026-10-24T14:30:00，界面上只留到分钟 */
  private shortTime(t: string): string {
    if (!t) return '';
    return t.replace('T', ' ').substring(0, 16);
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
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

        // 记录页签按角色换内容
        if (this.role === 'VISITOR') {
          TabContent() {
            // 访客的「记录 + 发起预约」合在这一个页签里，二级切换
            VisitorAppointmentHub({ tick: this.refreshTick })
          }.tabBar(this.recordTitle())
        } else if (this.role === 'HOST') {
          TabContent() {
            HostAppointments({ tick: this.refreshTick })
          }.tabBar(this.recordTitle())
        } else if (this.role === 'GUARD') {
          TabContent() {
            GateRecords({ tick: this.refreshTick })
          }.tabBar(this.recordTitle())
        } else {
          TabContent() {
            AdminWorkbench({ tick: this.refreshTick })
          }.tabBar(this.recordTitle())
        }

        TabContent() {
          this.NoticeTab()
        }.tabBar(this.NoticeTabBar())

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
        // 预约 / 核销随时会变，进「我的」时重新算一次概览
        if (index === this.profileIndex()) {
          this.loadProfileStats();
        }
      })
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')

    // 到访提醒浮层，盖在页签之上
    if (this.showReminder) {
      this.ReminderPopup()
    }
    }
    .width('100%').height('100%')
  }

  /**
   * 到访提醒弹窗。没用系统 showAlertDialog——登录跳转刚完成时它会静默不显示，
   * 自绘一层遮罩最稳，也方便把提醒做得显眼一点。
   */
  @Builder
  ReminderPopup() {
    Column() {
      Column({ space: 14 }) {
        Row({ space: 10 }) {
          SymbolGlyph($r('sys.symbol.info_circle')).fontSize(24).fontColor(['#FF9500'])
          Text(this.reminderTitle).fontSize(18).fontWeight(FontWeight.Bold)
            .fontColor('#18181A').layoutWeight(1)
        }
        .width('100%')

        Text(this.reminderContent)
          .fontSize(14).fontColor('#5E5E66').width('100%').lineHeight(22)

        Text('提醒会留在「消息 - 提醒」里，随时可以回看')
          .fontSize(12).fontColor('#8E8E93').width('100%')

        Button('知道了')
          .width('100%').height(44).fontSize(15)
          .backgroundColor('#007DFF').borderRadius(22)
          .onClick(() => this.closeReminder())
      }
      .width('82%').padding(22).backgroundColor(Color.White).borderRadius(20)
      .alignItems(HorizontalAlign.Start)
      .shadow({ radius: 24, color: '#33000000', offsetX: 0, offsetY: 6 })
    }
    .width('100%').height('100%')
    .backgroundColor('#66000000')
    .justifyContent(FlexAlign.Center)
  }

  private closeReminder() {
    const hit = this.pendingReminder;
    this.showReminder = false;
    this.pendingReminder = null;
    if (hit) {
      this.markRead(hit);
    }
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
  NoticeTabBar() {
    Column() {
      Badge({
        value: this.unreadCount() > 0 ? this.unreadCount().toString() : '',
        position: BadgePosition.RightTop,
        style: { badgeSize: 14, fontSize: 9, badgeColor: '#FF3B30' }
      }) {
        Text('消息').fontSize(14).fontColor('#5E5E66')
      }
    }
    .width('100%').height('100%').justifyContent(FlexAlign.Center)
  }

  @Builder
  NoticeTab() {
    Column() {
      if (this.notices.length === 0) {
        Column({ space: 12 }) {
          SymbolGlyph($r('sys.symbol.doc_text')).fontSize(50).fontColor(['#D1D1D6'])
          Text('暂无消息').fontColor('#8E8E93')
          Text('预约进展、审批结果、异常处理都会推到这里').fontSize(12).fontColor('#C7C7CC')
        }
        .width('100%').padding(40)
      } else {
        Scroll() {
          Column({ space: 12 }) {
            // 提醒记录单独可翻，日程提醒都在这儿留底
            Row({ space: 10 }) {
              Text('全部消息')
                .fontSize(13)
                .padding({ left: 14, right: 14, top: 6, bottom: 6 })
                .borderRadius(15)
                .backgroundColor(this.noticeFilter === 'ALL' ? '#007DFF' : '#F1F3F5')
                .fontColor(this.noticeFilter === 'ALL' ? Color.White : '#5E5E66')
                .onClick(() => this.noticeFilter = 'ALL')
              Text('提醒 (' + this.notices.filter((n: AppNotification) => n.type === 'REMINDER').length + ')')
                .fontSize(13)
                .padding({ left: 14, right: 14, top: 6, bottom: 6 })
                .borderRadius(15)
                .backgroundColor(this.noticeFilter === 'REMINDER' ? '#007DFF' : '#F1F3F5')
                .fontColor(this.noticeFilter === 'REMINDER' ? Color.White : '#5E5E66')
                .onClick(() => this.noticeFilter = 'REMINDER')
            }
            .width('100%')

            Row() {
              Text('共 ' + this.notices.length + ' 条，' + this.unreadCount() + ' 条未读')
                .fontSize(12).fontColor('#8E8E93').layoutWeight(1)
              if (this.unreadCount() > 0) {
                Text('全部已读').fontSize(12).fontColor('#007DFF')
                  .onClick(() => this.markAllRead())
              }
            }
            .width('100%')

            if (this.shownNotices().length === 0) {
              Text('还没有提醒记录').fontSize(13).fontColor('#8E8E93')
                .width('100%').padding(30).textAlign(TextAlign.Center)
            } else {
            ForEach(this.shownNotices(), (n: AppNotification) => {
              Column({ space: 6 }) {
                Row({ space: 6 }) {
                  if (!n.read) {
                    Circle({ width: 7, height: 7 }).fill('#FF3B30')
                  }
                  Text(n.title).fontSize(15).fontWeight(FontWeight.Bold).fontColor('#18181A')
                    .layoutWeight(1)
                  Text(this.shortTime(n.createdAt)).fontSize(12).fontColor('#8E8E93')
                }
                .width('100%')

                Text(n.content).fontSize(13).fontColor(n.read ? '#8E8E93' : '#5E5E66').width('100%')

                // 已读的给个「标为未读」，未读的点卡片本身变已读
                if (n.read) {
                  Text('标为未读').fontSize(11).fontColor('#8E8E93')
                    .padding({ top: 4 })
                    .onClick(() => this.markUnread(n))
                }
              }
              .width('100%').padding(16)
              .backgroundColor(n.read ? Color.White : '#F0F6FF')
              .borderRadius(16)
              .alignItems(HorizontalAlign.Start)
              .shadow({ radius: 6, color: '#0A000000', offsetX: 0, offsetY: 2 })
              .onClick(() => this.markRead(n))
            }, (n: AppNotification) => n.id.toString() + (n.read ? 'r' : 'u'))
            }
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

        // ---------- 我的数据 ----------
        Column({ space: 10 }) {
          Text('我的数据').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
          Row() {
            MetricCell({ label: this.statLabels()[0], value: this.statA.toString(), color: '#FF9500', pad: 6 })
            MetricCell({ label: this.statLabels()[1], value: this.statB.toString(), color: '#FF9500', pad: 6 })
            MetricCell({ label: this.statLabels()[2], value: this.statC.toString(), color: '#00B578', pad: 6 })
          }
          .width('100%')
          // 访客和受访人的预约统计都有 6 项，第二行单独放
          if (this.role === 'VISITOR') {
            Row() {
              MetricCell({ label: '已完成', value: this.statD.toString(), color: '#8E8E93', pad: 6 })
              MetricCell({ label: '未到访', value: this.statE.toString(), color: '#8E8E93', pad: 6 })
              MetricCell({ label: '被拒绝', value: this.statF.toString(), color: '#D32F2F', pad: 6 })
            }
            .width('100%')
          } else if (this.role === 'HOST') {
            Row() {
              MetricCell({ label: '访客在校内', value: this.statD.toString(), color: '#007DFF', pad: 6 })
              MetricCell({ label: '已完成', value: this.statE.toString(), color: '#8E8E93', pad: 6 })
              MetricCell({ label: '我拒绝过', value: this.statF.toString(), color: '#D32F2F', pad: 6 })
            }
            .width('100%')
          } else if (this.role === 'ADMIN') {
            Row() {
              MetricCell({ label: '校内人数', value: this.statD.toString(), color: '#007DFF', pad: 6 })
              MetricCell({ label: '超时未离校', value: this.statE.toString(), color: '#D32F2F', pad: 6 })
              MetricCell({ label: '名册人数', value: this.statF.toString(), color: '#007DFF', pad: 6 })
            }
            .width('100%')
            Row() {
              MetricCell({ label: '访问区域', value: this.statG.toString(), color: '#00B578', pad: 6 })
              MetricCell({ label: '系统账号', value: this.statH.toString(), color: '#18181A', pad: 6 })
              MetricCell({ label: '黑名单', value: this.statI.toString(), color: '#8E8E93', pad: 6 })
            }
            .width('100%')
          }
        }
        .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
        .alignItems(HorizontalAlign.Start)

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

        // ---------- 修改密码 ----------
        if (this.changingPwd) {
          Column({ space: 12 }) {
            Text('修改登录密码').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
            TextInput({ placeholder: '原密码', text: this.oldPwd })
              .type(InputType.Password)
              .onChange((v: string) => this.oldPwd = v)
              .backgroundColor('#F7F7F7')
            TextInput({ placeholder: '新密码（至少 6 位）', text: this.newPwd })
              .type(InputType.Password)
              .onChange((v: string) => this.newPwd = v)
              .backgroundColor('#F7F7F7')
            Row({ space: 12 }) {
              Button('确认修改').fontSize(14).height(40).layoutWeight(1)
                .onClick(() => this.submitChangePwd())
              Button('取消').fontSize(14).height(40).layoutWeight(1)
                .backgroundColor('#F1F3F5').fontColor('#5E5E66')
                .onClick(() => { this.changingPwd = false; this.oldPwd = ''; this.newPwd = ''; })
            }
            .width('100%')
          }
          .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
          .alignItems(HorizontalAlign.Start)
        } else {
          Button('修改登录密码')
            .width('100%').height(48).fontSize(15)
            .backgroundColor(Color.White).fontColor('#007DFF').borderRadius(24)
            .onClick(() => this.changingPwd = true)
        }

        // 演示切换角色：微信式切换账号页，点谁切谁，不用退出重登
        Button('切换账号')
          .width('100%').height(48).fontSize(15)
          .backgroundColor(Color.White).fontColor('#007DFF').borderRadius(24)
          .onClick(() => router.pushUrl({ url: 'pages/SwitchAccountPage' }))

        Button('退出登录')
          .width('100%').height(50).backgroundColor(Color.White).fontColor('#FF3B30')
          .borderRadius(24)
          .onClick(() => this.doLogout())

        // ---------- 使用说明（放最底部，别把操作按钮挤出首屏） ----------
        Column({ space: 10 }) {
          Text('使用说明').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
          Text(this.roleHint()).fontSize(13).fontColor('#5E5E66').width('100%')
          Divider().color('#F1F3F5')
          Text('· 预约需受访人确认、管理员审批，通过后方可进校').fontSize(12).fontColor('#8E8E93').width('100%')
          Text('· 动态通行码每 5 分钟刷新，请勿截图转发他人').fontSize(12).fontColor('#8E8E93').width('100%')
          Text('· 离校时请到门岗核销，超时未离校会产生异常提醒').fontSize(12).fontColor('#8E8E93').width('100%')
          Divider().color('#F1F3F5')
          this.InfoRow('系统版本', 'v1.0.0')
        }
        .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
        .alignItems(HorizontalAlign.Start)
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
