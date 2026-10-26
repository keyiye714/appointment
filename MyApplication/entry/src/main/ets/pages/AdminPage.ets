import { router } from '@kit.ArkUI';
import { NetworkService, ExceptionTicket } from '../utils/NetworkService';
import { StatCard } from './StatCard';

/**
 * 管理员首页 = 工作台。一眼看清有几件事等着办，点进去才是具体页面。
 * 原来这里是底部导航里再套一层顶部 Tabs，两层导航挤在一起，
 * 而且审批、名册这些本来就需要整屏空间。
 * 现在五个功能各自是 pages/Admin*Page.ets，从这里的卡片或入口行 push 过去。
 */
@Component
export struct AdminPage {
  /**
   * MainPage 切页签、以及从子页面返回时都会 +1。
   * 处理完工单回来，这几个数字得重新拉，不然还是旧的。
   */
  @Prop @Watch('onTick') tick: number = 0;

  @State pendingCount: number = 0;
  @State ticketCount: number = 0;
  @State rosterCount: number = 0;
  @State areaCount: number = 0;
  @State insideCount: number = 0;
  @State overdueCount: number = 0;
  @State blacklistCount: number = 0;
  @State userCount: number = 0;
  @State todayCount: number = 0;

  async aboutToAppear() {
    await this.load();
  }

  onTick() {
    this.load();
  }

  async load() {
    const pending = await NetworkService.getAdminPending();
    this.pendingCount = pending.ok && pending.data ? pending.data.length : 0;

    const tickets = await NetworkService.getExceptions();
    const list: ExceptionTicket[] = tickets.ok && tickets.data ? tickets.data : [];
    // 只数还没处理的。后端工单状态是 PENDING / RESOLVED（原来这里写的 'OPEN'，
    // 跟后端对不上，导致徽标恒为 0、工单页所有单子都显示"已处理"）
    this.ticketCount = list.filter((t: ExceptionTicket) => t.status === 'PENDING').length;

    const roster = await NetworkService.getAllRoster();
    this.rosterCount = roster.ok && roster.data ? roster.data.length : 0;

    const areas = await NetworkService.getAllAreas();
    this.areaCount = areas.ok && areas.data ? areas.data.length : 0;

    // 校内人数、超时未离校、今日预约这些一次统计接口全给，不用各个页面去数
    const stats = await NetworkService.getAdminStats();
    if (stats.ok && stats.data) {
      const ov = stats.data.overview;
      this.insideCount = ov.insideCount;
      this.overdueCount = ov.overdueCount;
      this.blacklistCount = ov.blacklistCount;
      this.userCount = ov.userCount;
      this.todayCount = ov.todayAppointments;
    }
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        // ---------- 概览：数字卡片本身就是入口 ----------
        Row({ space: 12 }) {
          StatCard({ label: '待审批', value: this.pendingCount.toString(), color: '#FF9500',
            url: 'pages/AdminApprovalPage' })
          StatCard({ label: '异常工单', value: this.ticketCount.toString(), color: '#D32F2F',
            url: 'pages/AdminTicketPage' })
        }
        .width('100%')

        Row({ space: 12 }) {
          StatCard({ label: '名册人数', value: this.rosterCount.toString(), color: '#007DFF',
            url: 'pages/AdminRosterPage' })
          StatCard({ label: '访问区域', value: this.areaCount.toString(), color: '#00B578',
            url: 'pages/AdminAreaPage' })
        }
        .width('100%')

        Row({ space: 12 }) {
          StatCard({ label: '校内人数', value: this.insideCount.toString(), color: '#007DFF',
            url: 'pages/AdminAppointmentsPage' })
          StatCard({ label: '超时未离校', value: this.overdueCount.toString(), color: '#D32F2F',
            url: 'pages/AdminTicketPage' })
        }
        .width('100%')

        Row({ space: 12 }) {
          StatCard({ label: '今日预约', value: this.todayCount.toString(), color: '#FF9500',
            url: 'pages/AdminStatsPage' })
          StatCard({ label: '系统账号', value: this.userCount.toString(), color: '#18181A',
            url: 'pages/AdminUserPage' })
        }
        .width('100%')

        // ---------- 入口 ----------
        Column() {
          EntryRow({ label: '预约审批', desc: '访客申请的终审，过了才能取通行码',
            badge: this.pendingCount, url: 'pages/AdminApprovalPage' })
          Divider().color('#F1F3F5')
          EntryRow({ label: '全部预约', desc: '按状态查全部预约单，可代访客出示通行码',
            badge: this.insideCount, url: 'pages/AdminAppointmentsPage' })
          Divider().color('#F1F3F5')
          EntryRow({ label: '异常工单', desc: '受访人拒绝、门岗上报、超时未离校',
            badge: this.ticketCount, url: 'pages/AdminTicketPage' })
          Divider().color('#F1F3F5')
          EntryRow({ label: '数据统计', desc: '来访趋势、状态分布、常客排行',
            badge: -1, url: 'pages/AdminStatsPage' })
          Divider().color('#F1F3F5')
          EntryRow({ label: '名册维护', desc: '访客能约到谁，由这份名单决定',
            badge: this.rosterCount, url: 'pages/AdminRosterPage' })
          Divider().color('#F1F3F5')
          EntryRow({ label: '访问区域', desc: '访客端区域下拉的数据源',
            badge: this.areaCount, url: 'pages/AdminAreaPage' })
          Divider().color('#F1F3F5')
          EntryRow({ label: '黑名单', desc: '被拉黑的访客提交预约会被直接拦下',
            badge: this.blacklistCount, url: 'pages/AdminBlacklistPage' })
          Divider().color('#F1F3F5')
          EntryRow({ label: '账号管理', desc: '新建门卫/管理员，封禁违规账号',
            badge: -1, url: 'pages/AdminUserPage' })
          Divider().color('#F1F3F5')
          EntryRow({ label: '操作日志', desc: '管理员做过的每一步都留痕',
            badge: -1, url: 'pages/AdminLogPage' })
          Divider().color('#F1F3F5')
          EntryRow({ label: '系统工具', desc: '手动触发离校管控、查看进出记录',
            badge: -1, url: 'pages/AdminSystemPage' })
        }
        .width('100%').padding({ left: 18, right: 18 })
        .backgroundColor(Color.White).borderRadius(20)
      }
      .width('92%').padding({ top: 16, bottom: 40 })
    }
    .width('100%').height('100%').align(Alignment.Top)
  }
}

/**
 * 工作台的功能入口行。同理用 @Prop，好让右侧的待办数能跟着刷新
 */
@Component
export struct EntryRow {
  @Prop label: string = '';
  @Prop desc: string = '';
  @Prop badge: number = -1;
  @Prop url: string = '';

  build() {
    Row({ space: 12 }) {
      Column({ space: 3 }) {
        Text(this.label).fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18181A')
        Text(this.desc).fontSize(12).fontColor('#8E8E93')
      }
      .alignItems(HorizontalAlign.Start).layoutWeight(1)

      // 系统工具那行传 -1，不显示徽标
      if (this.badge > 0) {
        Text(this.badge.toString())
          .fontSize(12).fontColor(Color.White)
          .padding({ left: 8, right: 8, top: 2, bottom: 2 })
          .borderRadius(10).backgroundColor('#FF3B30')
      }
      SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(16).fontColor(['#C7C7CC'])
    }
    .width('100%').padding({ top: 16, bottom: 16 })
    .onClick(() => router.pushUrl({ url: this.url }))
  }
}
