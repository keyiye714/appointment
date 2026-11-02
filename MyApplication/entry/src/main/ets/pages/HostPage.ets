import { router } from '@kit.ArkUI';
import { NetworkService } from '../utils/NetworkService';
import { Appointment } from '../models/Appointment';
import { statusText, statusColor } from '../utils/AppointmentStatus';
import { MetricCell } from './MetricCell';

/**
 * 受访人首页：学生和教职工共用。作为 MainPage 的「首页」页签嵌入。
 * 有人要来找你 → 在这里确认或拒绝。拒绝会自动生成异常工单交给管理员核实。
 * 规格里「异常上报」也是受访人的职责：约的人来了但形迹可疑、有人冒名顶替，
 * 从这里报给管理员。
 */
@Component
export struct HostPage {
  /**
   * MainPage 切页签、从子页面返回时 +1。
   * @Component 上的 onPageShow 不生效，只能靠父页面广播。
   */
  @Prop @Watch('onTick') tick: number = 0;

  @State pendingList: Appointment[] = [];
  /** 全部历史，只用来数概览，不直接渲染 */
  @State allList: Appointment[] = [];
  /** 正在拒绝哪一条预约，0 表示没有。点了拒绝才会展开理由选项 */
  @State rejectingId: number = 0;
  @State realName: string = '';

  /** 异常上报输入区是否展开 */
  @State reporting: boolean = false;
  @State exceptionDesc: string = '';

  private reasons: string[] = ['不认识此人', '信息不符', '不便接待'];

  async aboutToAppear() {
    this.realName = AppStorage.get<string>('realName') || '';
    await this.loadData();
  }

  onTick() {
    this.loadData();
  }

  async loadData() {
    const pending = await NetworkService.getHostPending();
    this.pendingList = pending.ok && pending.data ? pending.data : [];

    const all = await NetworkService.getHostAll();
    this.allList = all.ok && all.data ? all.data : [];
  }

  /** 数某个状态有几条，概览用 */
  countOf(status: string): number {
    return this.allList.filter((a: Appointment) => a.status === status).length;
  }

  /** 最近处理过的 5 条。审批完页面不至于只剩空态，也不用把整页历史铺满 */
  recentProcessed(): Appointment[] {
    return this.allList
      .filter((a: Appointment) => a.status !== 'PENDING_HOST' && a.status !== 'PENDING_ADMIN')
      .sort((x: Appointment, y: Appointment) => (y.id || 0) - (x.id || 0))
      .slice(0, 5);
  }

  openDetail(id: number) {
    const params: Record<string, number> = { 'id': id };
    router.pushUrl({ url: 'pages/AppointmentDetailPage', params: params });
  }

  async confirm(id: number) {
    const res = await NetworkService.hostConfirm(id);
    this.getUIContext().showAlertDialog({ message: res.message });
    if (res.ok) {
      await this.loadData();
    }
  }

  async reject(id: number, reason: string) {
    const res = await NetworkService.hostReject(id, reason);
    this.rejectingId = 0;
    this.getUIContext().showAlertDialog({ message: res.message });
    if (res.ok) {
      await this.loadData();
    }
  }

  async submitException() {
    if (!this.exceptionDesc) {
      this.getUIContext().showAlertDialog({ message: '请描述异常情况' });
      return;
    }
    const res = await NetworkService.reportHostException(this.exceptionDesc);
    this.getUIContext().showAlertDialog({ message: res.message });
    if (res.ok) {
      this.exceptionDesc = '';
      this.reporting = false;
    }
  }

  @Builder
  appointmentCard(item: Appointment) {
    Column({ space: 10 }) {
      Row() {
        Text(item.visitorName || '未知访客')
          .fontSize(17).fontWeight(FontWeight.Bold).fontColor('#18181A')
        Text(statusText(item.status))
          .fontSize(12)
          .padding({ left: 10, right: 10, top: 3, bottom: 3 })
          .borderRadius(12)
          .backgroundColor('#F1F3F5')
          .fontColor(statusColor(item.status))
      }
      .width('100%')
      .justifyContent(FlexAlign.SpaceBetween)

      Text('来访时间：' + (item.visitDate || '') + ' ' + (item.visitTimeStart || '') + ' - ' + (item.visitTimeEnd || ''))
        .fontSize(13).fontColor('#5E5E66').width('100%')

      Text('访问区域：' + (item.areaName || '-') + '　手机号：' + (item.visitorPhone || '-'))
        .fontSize(13).fontColor('#5E5E66').width('100%')

      Text('来访事由：' + (item.visitReason || '无'))
        .fontSize(13).fontColor('#5E5E66').width('100%')

      Text('查看详情 ›')
        .fontSize(13).fontColor('#007DFF').width('100%').textAlign(TextAlign.End)
        .onClick(() => this.openDetail(item.id || 0))

      if (item.rejectReason) {
        Text('拒绝理由：' + item.rejectReason)
          .fontSize(13).fontColor('#D32F2F').width('100%')
      }

      Divider().color('#F1F3F5')

      if (this.rejectingId === item.id) {
        Text('请选择拒绝理由：').fontSize(13).fontColor('#8E8E93').width('100%')
        Row({ space: 8 }) {
          ForEach(this.reasons, (reason: string) => {
            Button(reason)
              .fontSize(12).height(34)
              .backgroundColor('#FFEBEE').fontColor('#D32F2F')
              .onClick(() => this.reject(item.id || 0, reason))
          })
        }
        .width('100%')

        Button('取消')
          .fontSize(12).height(30).width('100%')
          .backgroundColor('#F1F3F5').fontColor('#5E5E66')
          .onClick(() => this.rejectingId = 0)
      } else {
        Row({ space: 12 }) {
          Button('确认认识')
            .fontSize(14).height(40).layoutWeight(1)
            .backgroundColor('#007DFF')
            .onClick(() => this.confirm(item.id || 0))

          Button('不认识')
            .fontSize(14).height(40).layoutWeight(1)
            .backgroundColor('#FFEBEE').fontColor('#D32F2F')
            .onClick(() => this.rejectingId = item.id || 0)
        }
        .width('100%')
      }
    }
    .width('100%').padding(16).backgroundColor(Color.White).borderRadius(16)
    .alignItems(HorizontalAlign.Start)
    .shadow({ radius: 6, color: '#0A000000', offsetX: 0, offsetY: 2 })
  }

  build() {
    Column() {
      Scroll() {
        Column({ space: 16 }) {
          // ---------- 概览 ----------
          Column({ space: 12 }) {
            Row() {
              MetricCell({ label: '待我确认', value: this.pendingList.length.toString(), color: '#FF9500', pad: 14 })
              MetricCell({ label: '待管理员审批', value: this.countOf('PENDING_ADMIN').toString(), color: '#FF9500', pad: 14 })
              MetricCell({ label: '已通过', value: this.countOf('APPROVED').toString(), color: '#00B578', pad: 14 })
            }
            .width('100%')
            Divider().color('#F1F3F5')
            Row() {
              MetricCell({ label: '访客在校内', value: this.countOf('INSIDE').toString(), color: '#007DFF', pad: 14 })
              MetricCell({ label: '已完成', value: this.countOf('FINISHED').toString(), color: '#00B578', pad: 14 })
              MetricCell({ label: '我拒绝过', value: this.countOf('REJECTED_HOST').toString(), color: '#D32F2F', pad: 14 })
            }
            .width('100%')
          }
          .width('100%').backgroundColor(Color.White).borderRadius(20)

          // ---------- 待确认 ----------
          Text('待我确认 (' + this.pendingList.length + ')')
            .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18181A')
            .width('100%')

          if (this.pendingList.length === 0) {
            Column({ space: 10 }) {
              SymbolGlyph($r('sys.symbol.checkmark_circle'))
                .fontSize(46).fontColor(['#D1D1D6'])
              Text('暂时没有人要来找你').fontColor('#8E8E93')
              Text('访客提交申请后会出现在这里，确认后才轮到管理员终审')
                .fontSize(12).fontColor('#C7C7CC')
            }
            .width('100%').padding(36)
          } else {
            ForEach(this.pendingList, (item: Appointment) => {
              this.appointmentCard(item)
            }, (item: Appointment) => (item.id || 0).toString())
          }

          // ---------- 最近处理记录：审批完不至于只剩一个空态 ----------
          Text('最近处理记录')
            .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18181A')
            .width('100%')

          if (this.recentProcessed().length === 0) {
            Text('确认或拒绝过的预约会留在这里，完整历史见「访客记录」页签')
              .fontSize(13).fontColor('#8E8E93').width('100%')
              .padding(16).backgroundColor(Color.White).borderRadius(16)
          } else {
            Column({ space: 1 }) {
              ForEach(this.recentProcessed(), (item: Appointment) => {
                Row({ space: 10 }) {
                  Column({ space: 4 }) {
                    Text(item.visitorName || '未知访客')
                      .fontSize(15).fontWeight(FontWeight.Medium).fontColor('#18181A')
                    Text((item.visitDate || '') + ' ' + (item.visitTimeStart || '')
                      + '　' + (item.visitReason || '无'))
                      .fontSize(12).fontColor('#8E8E93')
                  }
                  .layoutWeight(1).alignItems(HorizontalAlign.Start)

                  Text(statusText(item.status))
                    .fontSize(12).fontColor(statusColor(item.status))
                  Text('详情 ›').fontSize(12).fontColor('#007DFF')
                    .onClick(() => this.openDetail(item.id || 0))
                }
                .width('100%').padding(14).backgroundColor(Color.White)
              }, (item: Appointment) => (item.id || 0).toString() + (item.status || ''))
            }
            .width('100%').borderRadius(16).clip(true)
            .backgroundColor(Color.White)

            Text('全部记录见「访客记录」页签')
              .fontSize(12).fontColor('#8E8E93').width('100%')
          }

          // ---------- 异常提醒 ----------
          if (this.reporting) {
            Column({ space: 12 }) {
              Text('异常提醒').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
              Text('约的人来了但形迹可疑、有人冒名顶替、或者访客在校内滋事，'
                + '填在这里，管理员会收到工单。')
                .fontSize(12).fontColor('#8E8E93').width('100%')
              TextInput({ placeholder: '例如：来人自称是张某但拿不出证件', text: this.exceptionDesc })
                .onChange((v: string) => this.exceptionDesc = v)
                .backgroundColor('#F7F7F7')
              Row({ space: 12 }) {
                Button('提交').fontSize(14).height(40).layoutWeight(1)
                  .backgroundColor('#D32F2F')
                  .onClick(() => this.submitException())
                Button('取消').fontSize(14).height(40).layoutWeight(1)
                  .backgroundColor('#F1F3F5').fontColor('#5E5E66')
                  .onClick(() => this.reporting = false)
              }
              .width('100%')
            }
            .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
            .alignItems(HorizontalAlign.Start)
          } else {
            Button('发送异常提醒')
              .width('100%').height(46).fontSize(15)
              .backgroundColor('#FFEBEE').fontColor('#D32F2F').borderRadius(23)
              .onClick(() => this.reporting = true)
          }
        }
        .width('92%').padding({ top: 16, bottom: 40 })
      }
      .width('100%').layoutWeight(1).align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }
}
