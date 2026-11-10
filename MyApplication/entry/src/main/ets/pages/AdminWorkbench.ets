import { router } from '@kit.ArkUI';
import { NetworkService, ExceptionTicket } from '../utils/NetworkService';

/**
 * 管理员的「工作台」页签。原来它是首页的一部分，首页改成公告栏后搬到这里——
 * 首页先让人看到通知，要办的事集中在这一页。
 * 概览数字不在这儿了，都在「我的 → 我的数据」；这里只留带待办数的入口。
 */
@Component
export struct AdminWorkbench {
  @Prop @Watch('onTick') tick: number = 0;

  @State pendingCount: number = 0;
  @State ticketCount: number = 0;
  @State rosterCount: number = 0;
  @State insideCount: number = 0;
  @State blacklistCount: number = 0;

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
    // 只数还没处理的。后端工单状态是 PENDING / RESOLVED
    this.ticketCount = list.filter((t: ExceptionTicket) => t.status === 'PENDING').length;

    const roster = await NetworkService.getAllRoster();
    this.rosterCount = roster.ok && roster.data ? roster.data.length : 0;

    const stats = await NetworkService.getAdminStats();
    if (stats.ok && stats.data) {
      const ov = stats.data.overview;
      this.insideCount = ov.insideCount;
      this.blacklistCount = ov.blacklistCount;
    }
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        Text('工作台').fontSize(17).fontWeight(FontWeight.Bold).fontColor('#18181A')
          .width('100%')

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
          EntryRow({ label: '公告管理', desc: '发布闭校、暂停来访等通知，访客首页可见',
            badge: -1, url: 'pages/AdminAnnouncementPage' })
          Divider().color('#F1F3F5')
          EntryRow({ label: '预约设置', desc: '设置每周几/哪几天暂停预约，访客提交时自动拦截',
            badge: -1, url: 'pages/AdminBookingRulePage' })
          Divider().color('#F1F3F5')
          EntryRow({ label: '名册维护', desc: '访客能约到谁，由这份名单决定',
            badge: this.rosterCount, url: 'pages/AdminRosterPage' })
          Divider().color('#F1F3F5')
          EntryRow({ label: '访问区域', desc: '访客端区域下拉的数据源',
            badge: -1, url: 'pages/AdminAreaPage' })
          Divider().color('#F1F3F5')
          EntryRow({ label: '黑名单', desc: '被拉黑的访客提交预约会被直接拦下',
            badge: this.blacklistCount, url: 'pages/AdminBlacklistPage' })
          Divider().color('#F1F3F5')
          EntryRow({ label: '账号管理', desc: '新建门卫/管理员，封禁违规账号',
            badge: -1, url: 'pages/AdminUserPage' })
          // 【演示隐藏】操作日志与系统工具暂不开放，恢复时取消注释即可
          // Divider().color('#F1F3F5')
          // EntryRow({ label: '操作日志', desc: '管理员做过的每一步都留痕',
          //   badge: -1, url: 'pages/AdminLogPage' })
          // Divider().color('#F1F3F5')
          // EntryRow({ label: '系统工具', desc: '手动触发离校管控、查看进出记录',
          //   badge: -1, url: 'pages/AdminSystemPage' })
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
 * 工作台的功能入口行。用 @Prop 让右侧的待办数能跟着刷新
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
