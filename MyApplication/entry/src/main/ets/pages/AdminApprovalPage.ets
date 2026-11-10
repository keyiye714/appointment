import { router } from '@kit.ArkUI';
import { NetworkService, VisitorProfile, ProfileTicket } from '../utils/NetworkService';
import { Appointment } from '../models/Appointment';
import { PageHeader } from './PageHeader';
import { statusText, statusColor } from '../utils/AppointmentStatus';

/**
 * 预约审批。管理员工作台点「预约审批」进来。
 * 访客提交的预约先由受访人确认，再到管理员这里终审——这一步过了访客才取得到通行码。
 * 规格第 4 节要求审批时能看到该访客的历史访问次数、异常记录、黑名单命中情况，
 * 所以每条都带一个「查看访客底细」。
 */
@Entry
@Component
struct AdminApprovalPage {
  @State pendingList: Appointment[] = [];
  /** 最近处理过的 5 条，审批完页面不至于全空 */
  @State processed: Appointment[] = [];
  /** 查看全部审批：展开后列出管理员批过的所有单子 */
  @State showAllProcessed: boolean = false;
  @State processedAll: Appointment[] = [];
  @State rejectingId: number = 0;
  @State rejectReason: string = '';

  /** 命中的黑名单手机号。后端没有批量查询接口，进页面时逐条查一遍 */
  @State blacklistHits: string[] = [];
  @State hitReasons: string[] = [];

  /** 正在看谁的底细，空串表示没在看 */
  @State profileFor: string = '';
  @State profile: VisitorProfile | null = null;
  @State profileLoading: boolean = false;

  /** 实时刷新定时器，-1 表示没开 */
  private pollTimer: number = -1;

  async aboutToAppear() {
    await this.load();
    this.pollTimer = setInterval(() => { this.load(); }, 10000);
  }

  aboutToDisappear() {
    if (this.pollTimer !== -1) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
  }

  onPageShow() {
    this.load();
  }

  async load() {
    const res = await NetworkService.getAdminPending();
    this.pendingList = res.ok && res.data ? res.data : [];
    await this.checkBlacklist();

    const all = await NetworkService.getAllAppointments('');
    if (all.ok && all.data) {
      this.processed = all.data
        .filter((a: Appointment) => a.status !== 'PENDING_ADMIN' && a.status !== 'PENDING_HOST')
        .slice(0, 5);
    }
  }

  openDetail(id: number) {
    const params: Record<string, number> = { 'id': id };
    router.pushUrl({ url: 'pages/AppointmentDetailPage', params: params });
  }

  /**
   * 逐条查黑名单。预约提交时后端已经拦过一次，但那时候没进黑名单、
   * 后来被拉黑的情况也存在，审批时再看一眼。
   * ponytail: 逐条请求，待审批通常就几条；真要批量就给后端加个 check-batch。
   */
  async checkBlacklist() {
    const hits: string[] = [];
    const reasons: string[] = [];
    for (const item of this.pendingList) {
      const phone = item.visitorPhone;
      if (!phone) {
        continue;
      }
      const res = await NetworkService.checkBlacklist(phone, item.visitorIdCard || '');
      if (res.ok && res.data && res.data.hit) {
        hits.push(phone);
        reasons.push(phone + '：' + (res.data.reason || '未填写原因'));
      }
    }
    this.blacklistHits = hits;
    this.hitReasons = reasons;
  }

  isBlacklisted(phone: string | undefined): boolean {
    return !!phone && this.blacklistHits.includes(phone);
  }

  async openProfile(item: Appointment) {
    const phone = item.visitorPhone;
    if (!phone) {
      this.getUIContext().showAlertDialog({ message: '这条预约没留手机号，查不到历史记录' });
      return;
    }
    if (this.profileFor === phone) {
      this.profileFor = '';
      this.profile = null;
      return;
    }
    this.profileFor = phone;
    this.profileLoading = true;
    this.profile = null;
    const res = await NetworkService.getVisitorProfile(phone);
    this.profile = res.ok && res.data ? res.data : null;
    this.profileLoading = false;
  }

  async approve(id: number) {
    const res = await NetworkService.approveAppointment(id);
    this.getUIContext().showAlertDialog({ message: res.ok ? '已通过，访客可以取通行码了' : res.message });
    await this.load();
  }

  async reject(id: number) {
    if (!this.rejectReason) {
      this.getUIContext().showAlertDialog({ message: '请填写拒绝理由' });
      return;
    }
    const res = await NetworkService.rejectAppointment(id, this.rejectReason);
    this.rejectingId = 0;
    this.rejectReason = '';
    this.getUIContext().showAlertDialog({ message: res.ok ? '已拒绝' : res.message });
    await this.load();
  }

  /** 展开/收起全部审批记录，首次展开时拉全量（只留管理员批过的：通过 / 驳回） */
  private async toggleAllProcessed(): Promise<void> {
    this.showAllProcessed = !this.showAllProcessed;
    if (this.showAllProcessed && this.processedAll.length === 0) {
      const res = await NetworkService.getAllAppointments('');
      const list: Appointment[] = res.ok && res.data ? res.data : [];
      this.processedAll = list.filter((a: Appointment) =>
        a.status === 'APPROVED' || a.status === 'REJECTED_ADMIN');
    }
  }

  build() {
    Column() {
      PageHeader({ title: '预约审批' })

      Scroll() {
        Column({ space: 16 }) {
          // 这里只放待审批的单子，历史审批在下面「最近审批记录」里看全部
          Row() {
            Text('待审批（' + this.pendingList.length + '）')
              .fontSize(15).fontWeight(FontWeight.Bold).fontColor('#18181A')
          }
          .width('100%')

          if (this.hitReasons.length > 0) {
            Column({ space: 6 }) {
              Row({ space: 8 }) {
                SymbolGlyph($r('sys.symbol.exclamationmark_triangle_fill'))
                  .fontSize(18).fontColor(['#D32F2F'])
                Text('有 ' + this.hitReasons.length + ' 条申请命中黑名单')
                  .fontSize(14).fontWeight(FontWeight.Bold).fontColor('#D32F2F')
              }
              .width('100%')
              ForEach(this.hitReasons, (r: string) => {
                Text(r).fontSize(12).fontColor('#D32F2F').width('100%')
              }, (r: string) => r)
            }
            .width('100%').padding(14).backgroundColor('#FFEBEE').borderRadius(14)
            .alignItems(HorizontalAlign.Start)
          }

          if (this.pendingList.length === 0) {
            Column({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.checkmark_shield')).fontSize(50).fontColor(['#D1D1D6'])
              Text('暂无待审批申请').fontColor('#8E8E93')
              Text('访客提交、受访人确认后才会到这里').fontSize(12).fontColor('#C7C7CC')
            }
            .width('100%').padding(40)
          } else {
            ForEach(this.pendingList, (item: Appointment) => {
              Column({ space: 10 }) {
                Row() {
                  Text(item.visitorName || '未知访客')
                    .fontSize(17).fontWeight(FontWeight.Bold).fontColor('#18181A')
                  Text('待审批').fontSize(12).fontColor('#FF9500')
                }
                .width('100%').justifyContent(FlexAlign.SpaceBetween)

                if (this.isBlacklisted(item.visitorPhone)) {
                  Row({ space: 6 }) {
                    SymbolGlyph($r('sys.symbol.exclamationmark_triangle_fill'))
                      .fontSize(15).fontColor(['#D32F2F'])
                    Text('该访客在黑名单里，请谨慎审批')
                      .fontSize(12).fontColor('#D32F2F')
                  }
                  .width('100%').padding(8).backgroundColor('#FFEBEE').borderRadius(8)
                }

                Text('手机号：' + (item.visitorPhone || '-') + '　身份证：' + (item.visitorIdCard || '-'))
                  .fontSize(13).fontColor('#5E5E66').width('100%')
                Text('受访人：' + (item.hostName || '-') + '（' + (item.dormBuilding || '')
                  + ' ' + (item.dormRoom || '') + '）')
                  .fontSize(13).fontColor('#5E5E66').width('100%')
                Text('来访时间：' + (item.visitDate || '') + ' ' + (item.visitTimeStart || '')
                  + ' - ' + (item.visitTimeEnd || ''))
                  .fontSize(13).fontColor('#5E5E66').width('100%')
                Text('访问区域：' + (item.areaName || '-'))
                  .fontSize(13).fontColor('#5E5E66').width('100%')
                Text('来访事由：' + (item.visitReason || '无'))
                  .fontSize(13).fontColor('#5E5E66').width('100%')

                Text('查看详情 ›')
                  .fontSize(13).fontColor('#007DFF').width('100%').textAlign(TextAlign.End)
                  .onClick(() => this.openDetail(item.id || 0))

                // ---------- 访客底细 ----------
                Button(this.profileFor === item.visitorPhone ? '收起访客底细' : '查看访客底细')
                  .fontSize(13).height(34).width('100%')
                  .backgroundColor('#F1F3F5').fontColor('#5E5E66')
                  .onClick(() => this.openProfile(item))

                if (this.profileFor === item.visitorPhone) {
                  if (this.profileLoading) {
                    Text('查询中...').fontSize(13).fontColor('#8E8E93').width('100%').padding(10)
                  } else if (this.profile && this.profile.found) {
                    Column({ space: 8 }) {
                      Row() {
                        this.profileMetric('历史来访', this.profile.visitCount, '#18181A')
                        this.profileMetric('已完成', this.profile.finishedCount, '#00B578')
                        this.profileMetric('被拒绝', this.profile.rejectedCount, '#D32F2F')
                        this.profileMetric('未到访', this.profile.noShowCount, '#8E8E93')
                      }
                      .width('100%')

                      Text('异常记录：' + this.profile.ticketCount + ' 条')
                        .fontSize(13).fontColor('#5E5E66').width('100%')
                      ForEach(this.profile.tickets, (t: ProfileTicket) => {
                        Text('· ' + t.description)
                          .fontSize(12).fontColor('#8E8E93').width('100%')
                      }, (t: ProfileTicket) => t.createdAt + t.description)

                      Text('上次来访：' + (this.profile.lastVisitDate || '无记录'))
                        .fontSize(12).fontColor('#8E8E93').width('100%')

                      if (this.profile.blacklistHit) {
                        Text('黑名单命中：' + (this.profile.blacklistReason || '未填写原因'))
                          .fontSize(13).fontColor('#D32F2F').width('100%')
                      } else {
                        Text('不在黑名单中').fontSize(12).fontColor('#00B578').width('100%')
                      }
                    }
                    .width('100%').padding(12).backgroundColor('#F7F9FA').borderRadius(10)
                    .alignItems(HorizontalAlign.Start)
                  } else {
                    Text('这是该访客的第一次来访，没有历史记录')
                      .fontSize(13).fontColor('#8E8E93').width('100%').padding(10)
                  }
                }

                Divider().color('#F1F3F5')

                if (this.rejectingId === item.id) {
                  TextInput({ placeholder: '请填写拒绝理由', text: this.rejectReason })
                    .onChange((v: string) => this.rejectReason = v)
                    .backgroundColor('#F7F7F7')
                  Row({ space: 12 }) {
                    Button('确认拒绝').fontSize(14).height(40).layoutWeight(1)
                      .backgroundColor('#FFEBEE').fontColor('#D32F2F')
                      .onClick(() => this.reject(item.id || 0))
                    Button('取消').fontSize(14).height(40).layoutWeight(1)
                      .backgroundColor('#F1F3F5').fontColor('#5E5E66')
                      .onClick(() => { this.rejectingId = 0; this.rejectReason = ''; })
                  }
                  .width('100%')
                } else {
                  Row({ space: 12 }) {
                    Button('通过').fontSize(14).height(40).layoutWeight(1)
                      .backgroundColor('#007DFF')
                      .onClick(() => this.approve(item.id || 0))
                    Button('拒绝').fontSize(14).height(40).layoutWeight(1)
                      .backgroundColor('#FFEBEE').fontColor('#D32F2F')
                      .onClick(() => this.rejectingId = item.id || 0)
                  }
                  .width('100%')
                }
              }
              .width('100%').padding(16).backgroundColor(Color.White).borderRadius(16)
              .alignItems(HorizontalAlign.Start)
              .shadow({ radius: 6, color: '#0A000000', offsetX: 0, offsetY: 2 })
            }, (item: Appointment) => (item.id || 0).toString())
          }

          // ---------- 最近审批记录：审批完不至于只剩一个空态 ----------
          Row() {
            Text(this.showAllProcessed
              ? '全部审批记录（' + this.processedAll.length + '）'
              : '最近预约审批')
              .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18181A')
              .layoutWeight(1)
            Text(this.showAllProcessed ? '收起，返回待审批 ‹' : '查看全部审批 ›')
              .fontSize(13).fontColor('#007DFF')
              .onClick(() => this.toggleAllProcessed())
          }
          .width('100%')

          if (this.showAllProcessed) {
            if (this.processedAll.length === 0) {
              Text('还没有审批记录').fontSize(13).fontColor('#8E8E93')
                .padding(16).backgroundColor(Color.White).borderRadius(16)
            } else {
              Column({ space: 1 }) {
                ForEach(this.processedAll, (item: Appointment) => {
                  Row({ space: 10 }) {
                    Column({ space: 4 }) {
                      Text(item.visitorName || '未知访客')
                        .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#18181A')
                      Text((item.visitDate || '') + ' ' + (item.visitTimeStart || '')
                        + '　受访人 ' + (item.hostName || '-'))
                        .fontSize(12).fontColor('#8E8E93')
                    }
                    .layoutWeight(1).alignItems(HorizontalAlign.Start)

                    Text(statusText(item.status, item.visitDate))
                      .fontSize(12).fontColor(statusColor(item.status, item.visitDate))
                    Text('详情 ›').fontSize(12).fontColor('#007DFF')
                      .onClick(() => this.openDetail(item.id || 0))
                  }
                  .width('100%').padding(14).backgroundColor(Color.White)
                }, (item: Appointment) => (item.id || 0).toString() + (item.status || ''))
              }
              .width('100%').borderRadius(16).clip(true)
              .backgroundColor(Color.White)
            }
          } else if (this.processed.length === 0) {
            Text('处理过的预约会留在这里，完整列表见「全部预约」')
              .fontSize(13).fontColor('#8E8E93').width('100%')
              .padding(16).backgroundColor(Color.White).borderRadius(16)
          } else {
            Column({ space: 1 }) {
              ForEach(this.processed, (item: Appointment) => {
                Row({ space: 10 }) {
                  Column({ space: 4 }) {
                    Text(item.visitorName || '未知访客')
                      .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#18181A')
                    Text((item.visitDate || '') + ' ' + (item.visitTimeStart || '')
                      + '　受访人 ' + (item.hostName || '-'))
                      .fontSize(12).fontColor('#8E8E93')
                  }
                  .layoutWeight(1).alignItems(HorizontalAlign.Start)

                  Text(statusText(item.status, item.visitDate))
                    .fontSize(12).fontColor(statusColor(item.status, item.visitDate))
                  Text('详情 ›').fontSize(12).fontColor('#007DFF')
                    .onClick(() => this.openDetail(item.id || 0))
                }
                .width('100%').padding(14).backgroundColor(Color.White)
              }, (item: Appointment) => (item.id || 0).toString() + (item.status || ''))
            }
            .width('100%').borderRadius(16).clip(true)
            .backgroundColor(Color.White)
          }
        }
        .width('92%').padding({ top: 16, bottom: 40 })
      }
      .width('100%').layoutWeight(1).align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }

  @Builder
  profileMetric(label: string, value: number, color: string) {
    Column({ space: 2 }) {
      Text(value.toString()).fontSize(18).fontWeight(FontWeight.Bold).fontColor(color)
      Text(label).fontSize(11).fontColor('#8E8E93')
    }
    .layoutWeight(1).alignItems(HorizontalAlign.Center)
  }
}
