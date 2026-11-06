import { router } from '@kit.ArkUI';
import { NetworkService } from '../utils/NetworkService';
import { Appointment } from '../models/Appointment';
import { statusText, statusColor } from '../utils/AppointmentStatus';
import { SearchBar, inDateRange } from './SearchBar';

/**
 * 受访人的「访客记录」页签。原来这些东西全在首页上，首页改成公告栏后搬到了这里。
 * 上面是得动手的「待我确认」，下面是只读的历史；「异常提醒」也放这儿——
 * 约的人来了但形迹可疑、有人冒名顶替，从这里报给管理员。
 */
@Component
export struct HostAppointments {
  /** MainPage 每次切页签就 +1，用来触发重新拉取 */
  @Prop @Watch('onTick') tick: number = 0;

  @State allList: Appointment[] = [];
  /** 一屏 20 条，多的点「加载更多」 */
  @State limit: number = 20;
  /** 正在拒绝哪一条预约，0 表示没有。点了拒绝才会展开理由选项 */
  @State rejectingId: number = 0;
  /** 异常提醒输入区是否展开 */
  @State reporting: boolean = false;
  @State exceptionDesc: string = '';
  /** 查询：关键字 + 来访日期区间 */
  @State keyword: string = '';
  @State dateFrom: string = '';
  @State dateTo: string = '';

  private reasons: string[] = ['不认识此人', '信息不符', '不便接待'];

  async aboutToAppear() {
    await this.loadList();
  }

  onTick() {
    this.loadList();
  }

  async loadList() {
    const res = await NetworkService.getHostAll();
    this.allList = res.ok && res.data ? res.data : [];
    // 轮询会反复走这里，limit 不能重置，否则「加载更多」10 秒后被折回去
  }

  /** 模糊匹配：访客、事由、日期、区域、手机号、状态，命中任一即可 */
  private match(a: Appointment): boolean {
    const k = this.keyword.trim();
    const hit = !k ||
      (a.visitorName || '').includes(k) ||
      (a.hostName || '').includes(k) ||
      (a.visitReason || '').includes(k) ||
      (a.visitDate || '').includes(k) ||
      (a.areaName || '').includes(k) ||
      (a.visitorPhone || '').includes(k) ||
      statusText(a.status, a.visitDate).includes(k);
    return hit && inDateRange(a.visitDate || '', this.dateFrom, this.dateTo);
  }

  /** 等我确认的排在最上面，这些是要动手的 */
  private pendingList(): Appointment[] {
    return this.allList.filter((a: Appointment) => a.status === 'PENDING_HOST' && this.match(a));
  }

  /** 处理过的不算历史之外的东西，全部列出（分页） */
  private historyList(): Appointment[] {
    return this.allList.filter((a: Appointment) => a.status !== 'PENDING_HOST' && this.match(a));
  }

  openDetail(id: number) {
    const params: Record<string, number> = { 'id': id };
    router.pushUrl({ url: 'pages/AppointmentDetailPage', params: params });
  }

  async confirm(id: number) {
    const res = await NetworkService.hostConfirm(id);
    this.rejectingId = 0;
    this.getUIContext().showAlertDialog({ message: res.message });
    if (res.ok) {
      await this.loadList();
    }
  }

  async reject(id: number, reason: string) {
    const res = await NetworkService.hostReject(id, reason);
    this.rejectingId = 0;
    this.getUIContext().showAlertDialog({ message: res.message });
    if (res.ok) {
      await this.loadList();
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
  pendingCard(item: Appointment) {
    Column({ space: 10 }) {
      Row() {
        Text(item.visitorName || '未知访客')
          .fontSize(17).fontWeight(FontWeight.Bold).fontColor('#18181A')
        Text(statusText(item.status, item.visitDate))
          .fontSize(12)
          .padding({ left: 10, right: 10, top: 3, bottom: 3 })
          .borderRadius(12)
          .backgroundColor('#F1F3F5')
          .fontColor(statusColor(item.status, item.visitDate))
      }
      .width('100%').justifyContent(FlexAlign.SpaceBetween)

      Text('来访时间：' + (item.visitDate || '') + ' ' + (item.visitTimeStart || '')
        + ' - ' + (item.visitTimeEnd || ''))
        .fontSize(13).fontColor('#5E5E66').width('100%')

      Text('访问区域：' + (item.areaName || '-') + '　手机号：' + (item.visitorPhone || '-'))
        .fontSize(13).fontColor('#5E5E66').width('100%')

      Text('来访事由：' + (item.visitReason || '无'))
        .fontSize(13).fontColor('#5E5E66').width('100%')

      Text('查看详情 ›')
        .fontSize(13).fontColor('#007DFF').width('100%').textAlign(TextAlign.End)
        .onClick(() => this.openDetail(item.id || 0))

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
          SearchBar({
            keyword: this.keyword,
            dateFrom: this.dateFrom,
            dateTo: this.dateTo,
            placeholder: '搜索访客 / 事由 / 日期 / 区域',
            matched: this.pendingList().length + this.historyList().length,
            onKeyword: (v: string) => this.keyword = v,
            onDateFrom: (v: string) => this.dateFrom = v,
            onDateTo: (v: string) => this.dateTo = v
          })

          // ---------- 待我确认 ----------
          if (this.pendingList().length > 0) {
            Text('待我确认 (' + this.pendingList().length + ')')
              .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18181A')
              .width('100%')

            ForEach(this.pendingList(), (item: Appointment) => {
              this.pendingCard(item)
            }, (item: Appointment) => (item.id || 0).toString())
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
            .width('100%').padding(18).backgroundColor(Color.White).borderRadius(16)
            .alignItems(HorizontalAlign.Start)
          } else {
            Button('发送异常提醒')
              .width('100%').height(44).fontSize(14)
              .backgroundColor('#FFEBEE').fontColor('#D32F2F').borderRadius(22)
              .onClick(() => this.reporting = true)
          }

          // ---------- 历史 ----------
          // 没查询时就是全部记录；查询了才只列命中项，标题也跟着说实话
          Text((this.keyword || this.dateFrom || this.dateTo ? '筛选结果 (' : '全部记录 (')
            + this.historyList().length + ')')
            .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18181A')
            .width('100%')

          if (this.historyList().length === 0) {
            Column({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.doc_text')).fontSize(50).fontColor(['#D1D1D6'])
              Text(this.keyword || this.dateFrom || this.dateTo
                ? '没有匹配的访客记录' : '暂无访客记录').fontColor('#8E8E93')
            }
            .width('100%').padding(40)
          } else {
            ForEach(this.historyList().slice(0, this.limit), (item: Appointment) => {
              Column({ space: 10 }) {
                Row() {
                  Text(item.visitorName || '未知访客')
                    .fontSize(17).fontWeight(FontWeight.Bold).fontColor('#18181A')
                  Text(statusText(item.status, item.visitDate))
                    .fontSize(12)
                    .padding({ left: 10, right: 10, top: 3, bottom: 3 })
                    .borderRadius(12).backgroundColor('#F1F3F5')
                    .fontColor(statusColor(item.status, item.visitDate))
                }
                .width('100%').justifyContent(FlexAlign.SpaceBetween)

                Text('来访时间：' + (item.visitDate || '') + ' ' + (item.visitTimeStart || '')
                  + ' - ' + (item.visitTimeEnd || ''))
                  .fontSize(13).fontColor('#5E5E66').width('100%')

                Text('访问区域：' + (item.areaName || '-'))
                  .fontSize(13).fontColor('#5E5E66').width('100%')

                Text('来访事由：' + (item.visitReason || '无'))
                  .fontSize(13).fontColor('#5E5E66').width('100%')

                if (item.rejectReason) {
                  Text('拒绝理由：' + item.rejectReason)
                    .fontSize(13).fontColor('#D32F2F').width('100%')
                }

                Text('查看详情 ›')
                  .fontSize(13).fontColor('#007DFF').width('100%').textAlign(TextAlign.End)
                  .onClick(() => this.openDetail(item.id || 0))
              }
              .width('100%').padding(16).backgroundColor(Color.White).borderRadius(16)
              .alignItems(HorizontalAlign.Start)
              .shadow({ radius: 6, color: '#0A000000', offsetX: 0, offsetY: 2 })
            })

            if (this.historyList().length > this.limit) {
              Button('加载更多（还有 ' + (this.historyList().length - this.limit) + ' 条）')
                .width('100%').height(44).fontSize(14)
                .backgroundColor(Color.White).fontColor('#007DFF')
                .onClick(() => this.limit += 20)
            }
          }
        }
        .width('92%').padding({ top: 16, bottom: 40 })
      }
      .width('100%').layoutWeight(1).align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }
}
