import { router } from '@kit.ArkUI';
import { NetworkService, StatusCount, NameCount, DayCount, VisitorRank } from '../utils/NetworkService';
import { PageHeader } from './PageHeader';
import { MetricCell } from './MetricCell';
import { statusText } from '../utils/AppointmentStatus';

/**
 * 访客数据统计。管理员工作台点「数据统计」进来。
 * 规格里这块是管理员的明确职责，后端 /api/admin/stats 一次把概览、
 * 状态分布、区域分布、近 7 天趋势、常客排行全返回，这里只负责画。
 */
@Entry
@Component
struct AdminStatsPage {
  @State loading: boolean = true;

  // 概览数字。后端返回的是嵌套对象，拆成平铺的 @State，
  // 免得 build() 里到处写非空判断
  @State total: number = 0;
  @State today: number = 0;
  @State week: number = 0;
  @State inside: number = 0;
  @State overdue: number = 0;
  @State pendingHost: number = 0;
  @State pendingAdmin: number = 0;
  @State finished: number = 0;
  @State openTickets: number = 0;
  @State blacklist: number = 0;
  @State roster: number = 0;
  @State registered: number = 0;
  @State areaCount: number = 0;
  @State userCount: number = 0;

  @State byStatus: StatusCount[] = [];
  @State byArea: NameCount[] = [];
  @State trend: DayCount[] = [];
  @State topVisitors: VisitorRank[] = [];

  async aboutToAppear() {
    await this.load();
  }

  async load() {
    const res = await NetworkService.getAdminStats();
    if (res.ok && res.data) {
      const d = res.data;
      this.total = d.overview.totalAppointments;
      this.today = d.overview.todayAppointments;
      this.week = d.overview.weekAppointments;
      this.inside = d.overview.insideCount;
      this.overdue = d.overview.overdueCount;
      this.pendingHost = d.overview.pendingHost;
      this.pendingAdmin = d.overview.pendingAdmin;
      this.finished = d.overview.finishedCount;
      this.openTickets = d.overview.openTickets;
      this.blacklist = d.overview.blacklistCount;
      this.roster = d.overview.rosterCount;
      this.registered = d.overview.registeredCount;
      this.areaCount = d.overview.areaCount;
      this.userCount = d.overview.userCount;

      this.byStatus = d.byStatus;
      this.byArea = d.byArea;
      this.trend = d.last7days;
      this.topVisitors = d.topVisitors;
    }
    this.loading = false;
  }

  /** 从状态分布点进去，看这个状态的全部预约 */
  openStatus(status: string) {
    const params: Record<string, string> = { 'status': status };
    router.pushUrl({ url: 'pages/AdminAppointmentsPage', params: params });
  }

  maxOf(values: number[]): number {
    let max = 1;
    values.forEach((v: number) => {
      if (v > max) {
        max = v;
      }
    });
    return max;
  }

  build() {
    Column() {
      PageHeader({ title: '数据统计' })

      Scroll() {
        Column({ space: 16 }) {
          if (this.loading) {
            Text('加载中...').fontSize(14).fontColor('#8E8E93').padding(30)
          } else {
            // ---------- 概览 ----------
            Column() {
              Row() {
                MetricCell({ label: '预约总数', value: this.total.toString(), color: '#18181A', pad: 14 })
                MetricCell({ label: '今日预约', value: this.today.toString(), color: '#007DFF', pad: 14 })
                MetricCell({ label: '近 7 天', value: this.week.toString(), color: '#007DFF', pad: 14 })
              }
              .width('100%')
              Divider().color('#F1F3F5')
              Row() {
                MetricCell({ label: '校内人数', value: this.inside.toString(), color: '#00B578', pad: 14 })
                MetricCell({ label: '超时未离校', value: this.overdue.toString(), color: '#D32F2F', pad: 14 })
                MetricCell({ label: '未处理工单', value: this.openTickets.toString(), color: '#D32F2F', pad: 14 })
              }
              .width('100%')
              Divider().color('#F1F3F5')
              Row() {
                MetricCell({ label: '待受访人确认', value: this.pendingHost.toString(), color: '#FF9500', pad: 14 })
                MetricCell({ label: '待管理员审批', value: this.pendingAdmin.toString(), color: '#FF9500', pad: 14 })
                MetricCell({ label: '已完成访问', value: this.finished.toString(), color: '#00B578', pad: 14 })
              }
              .width('100%')
            }
            .width('100%').backgroundColor(Color.White).borderRadius(20)

            // ---------- 基础数据规模 ----------
            Column({ space: 12 }) {
              Text('基础数据').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
              Row() {
                MetricCell({ label: '名册人数', value: this.roster.toString(), color: '#18181A', pad: 14 })
                MetricCell({ label: '已注册受访人', value: this.registered.toString(), color: '#18181A', pad: 14 })
                MetricCell({ label: '启用区域', value: this.areaCount.toString(), color: '#18181A', pad: 14 })
                MetricCell({ label: '系统账号', value: this.userCount.toString(), color: '#18181A', pad: 14 })
              }
              .width('100%')
              Row() {
                MetricCell({ label: '黑名单', value: this.blacklist.toString(), color: '#D32F2F', pad: 14 })
              }
              .width('100%')
            }
            .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
            .alignItems(HorizontalAlign.Start)

            // ---------- 近 7 天来访量 ----------
            Column({ space: 14 }) {
              Text('近 7 天来访量').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
              Row({ space: 6 }) {
                ForEach(this.trend, (d: DayCount) => {
                  Column({ space: 6 }) {
                    Text(d.count.toString()).fontSize(11).fontColor('#8E8E93')
                    Column()
                      .width('100%')
                      // 最矮留 4px，0 也要看得见那一格，不然图会缺一块
                      .height(Math.max(4, d.count * 90 / this.maxOf(this.trend.map((x: DayCount) => x.count))))
                      .backgroundColor(d.count > 0 ? '#007DFF' : '#E5E5EA')
                      .borderRadius(4)
                    Text(d.date.substring(5)).fontSize(10).fontColor('#8E8E93')
                  }
                  .layoutWeight(1).height(130)
                  .justifyContent(FlexAlign.End)
                }, (d: DayCount) => d.date + d.count)
              }
              .width('100%').alignItems(VerticalAlign.Bottom)
            }
            .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
            .alignItems(HorizontalAlign.Start)

            // ---------- 按状态分布 ----------
            Column({ space: 12 }) {
              Text('预约状态分布').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
              if (this.byStatus.length === 0) {
                this.emptyHint('还没有预约数据')
              } else {
                ForEach(this.byStatus, (s: StatusCount) => {
                  this.bar(statusText(s.status), s.count,
                    this.maxOf(this.byStatus.map((x: StatusCount) => x.count)), '#007DFF', s.status)
                }, (s: StatusCount) => s.status + s.count)
              }
            }
            .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
            .alignItems(HorizontalAlign.Start)

            // ---------- 按访问区域分布 ----------
            Column({ space: 12 }) {
              Text('访问区域分布').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
              if (this.byArea.length === 0) {
                this.emptyHint('还没有区域访问数据')
              } else {
                ForEach(this.byArea, (a: NameCount) => {
                  this.bar(a.name, a.count,
                    this.maxOf(this.byArea.map((x: NameCount) => x.count)), '#00B578', '')
                }, (a: NameCount) => a.name + a.count)
              }
            }
            .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
            .alignItems(HorizontalAlign.Start)

            // ---------- 常客排行 ----------
            Column({ space: 12 }) {
              Text('来访次数排行').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
              if (this.topVisitors.length === 0) {
                this.emptyHint('还没有访客记录')
              } else {
                ForEach(this.topVisitors, (v: VisitorRank, index: number) => {
                  Row({ space: 12 }) {
                    Text((index + 1).toString())
                      .fontSize(13).fontWeight(FontWeight.Bold).fontColor(Color.White)
                      .width(22).height(22).textAlign(TextAlign.Center)
                      .borderRadius(11)
                      .backgroundColor(index === 0 ? '#FF9500' : '#C7C7CC')
                    Column({ space: 2 }) {
                      Text(v.name || '未知').fontSize(14).fontColor('#18181A')
                      Text(v.phone || '').fontSize(12).fontColor('#8E8E93')
                    }
                    .alignItems(HorizontalAlign.Start).layoutWeight(1)
                    Text(v.count + ' 次').fontSize(13).fontColor('#007DFF')
                  }
                  .width('100%').padding({ top: 8, bottom: 8 })
                }, (v: VisitorRank) => v.phone + v.count)
              }
            }
            .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
            .alignItems(HorizontalAlign.Start)

            Text('统计口径：预约量按来访日期算；校内人数取当前状态为「在校内」的进出记录。')
              .fontSize(12).fontColor('#8E8E93').width('100%')
          }
        }
        .width('92%').padding({ top: 16, bottom: 40 })
      }
      .width('100%').layoutWeight(1).align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }

  @Builder
  bar(label: string, count: number, max: number, color: string, status: string) {
    Row({ space: 10 }) {
      Text(label).fontSize(13).fontColor('#5E5E66').width(80).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      Column() {
        Row()
          .height(14)
          .width(Math.max(6, count * 100 / max) + '%')
          .backgroundColor(color)
          .borderRadius(7)
      }
      .layoutWeight(1).alignItems(HorizontalAlign.Start)
      Text(count.toString()).fontSize(13).fontColor('#18181A').width(34).textAlign(TextAlign.End)
      if (status) {
        Text('›').fontSize(14).fontColor('#C7C7CC')
      }
    }
    .width('100%').padding({ top: 4, bottom: 4 })
    .onClick(() => {
      if (status) {
        this.openStatus(status);
      }
    })
  }

  @Builder
  emptyHint(text: string) {
    Text(text).fontSize(13).fontColor('#8E8E93').width('100%').padding(12)
      .textAlign(TextAlign.Center)
  }
}
