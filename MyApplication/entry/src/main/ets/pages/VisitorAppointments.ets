import { router } from '@kit.ArkUI';
import { NetworkService } from '../utils/NetworkService';
import { Appointment } from '../models/Appointment';
import { statusText, statusColor } from '../utils/AppointmentStatus';
import { StatusTracker } from './StatusTracker';
import { SearchBar, inDateRange } from './SearchBar';

/**
 * 访客的「我的预约」页签，从 VisitorPage 里拆出来。
 * 拆的理由：预约列表和「发起新预约」不是一回事——原来提交完得往下滚
 * 才能看见自己刚提交的那条，动态通行码更是埋在列表最底下。
 */
@Component
export struct VisitorAppointments {
  /**
   * MainPage 每次切页签就 +1，靠它触发重新拉取。
   * 提交预约发生在「首页」那个组件里，这边收不到通知，只能切过来时刷。
   */
  @Prop @Watch('onTick') tick: number = 0;

  @State myList: Appointment[] = [];
  /** 一屏 20 条，多的点「加载更多」 */
  @State limit: number = 20;
  /** 查询关键字：受访人 / 事由 / 状态 / 日期，本地模糊匹配 */
  @State keyword: string = '';
  /** 时间筛选：按来访日期区间，空表示不限 */
  @State dateFrom: string = '';
  @State dateTo: string = '';

  async aboutToAppear() {
    await this.loadMyList();
  }

  onTick() {
    this.loadMyList();
  }

  async loadMyList() {
    const res = await NetworkService.getMyAppointments();
    this.myList = res.ok && res.data ? res.data : [];
    // 轮询会反复走这里，limit 不能重置，否则「加载更多」10 秒后被折回去
  }

  openDetail(id: number) {
    const params: Record<string, number> = { 'id': id };
    router.pushUrl({ url: 'pages/AppointmentDetailPage', params: params });
  }

  /** 查询：受访人、事由、状态、日期，命中任一就算 */
  private filtered(): Appointment[] {
    const k = this.keyword.trim();
    return this.myList.filter((a: Appointment) => {
      const hitKeyword = !k ||
        (a.hostName || '').includes(k) ||
        (a.visitReason || '').includes(k) ||
        (a.visitDate || '').includes(k) ||
        (a.areaName || '').includes(k) ||
        statusText(a.status, a.visitDate).includes(k);
      return hitKeyword && inDateRange(a.visitDate || '', this.dateFrom, this.dateTo);
    });
  }

  /** 删除记录。还没走完的先取消，别让访客把进行中的预约藏掉 */
  private confirmDelete(item: Appointment) {
    const id = item.id || 0;
    if (item.status === 'PENDING_HOST' || item.status === 'PENDING_ADMIN'
      || item.status === 'APPROVED' || item.status === 'INSIDE') {
      this.getUIContext().showAlertDialog({ message: '进行中的预约不能删除，请先取消' });
      return;
    }
    this.getUIContext().showAlertDialog({
      title: '删除这条记录？',
      message: '删除后不再出现在「预约记录」里，门岗的进出记录不受影响。',
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: '删除',
        fontColor: '#FF3B30',
        action: () => {
          this.doDelete(id);
        }
      }
    });
  }

  private async doDelete(id: number) {
    const res = await NetworkService.deleteAppointment(id);
    if (!res.ok) {
      this.getUIContext().showAlertDialog({ message: res.message });
      return;
    }
    await this.loadMyList();
  }

  // ---------- 动态通行码 ----------

  /** 通行码只在来访当天可出示，日期对不上就别给入口 */
  private isToday(d: string | undefined): boolean {
    const now = new Date();
    const m = (now.getMonth() + 1).toString().padStart(2, '0');
    const day = now.getDate().toString().padStart(2, '0');
    return d === `${now.getFullYear()}-${m}-${day}`;
  }

  /** 后端给的是 2026-11-06 09:12，直接显示到分钟 */
  private fmt(t: string | undefined): string {
    if (!t) {
      return '-';
    }
    return t.replace('T', ' ').substring(0, 16);
  }

  /**
   * 通行码放到单独一页去展示。原来嵌在列表卡片里，列表每 10 秒自动重拉，
   * 一刷新页面就跳回顶部，访客看着就像「码只显示一次就没了」。
   */
  openCredential(id: number) {
    const params: Record<string, number> = { 'id': id };
    router.pushUrl({ url: 'pages/CredentialPage', params: params });
  }

  build() {
    Column() {
      Scroll() {
        Column({ space: 16 }) {
          // 查询：关键字 + 时间区间。不填就是全部记录
          SearchBar({
            keyword: this.keyword,
            dateFrom: this.dateFrom,
            dateTo: this.dateTo,
            placeholder: '搜索受访人 / 事由 / 状态 / 日期',
            matched: this.filtered().length,
            onKeyword: (v: string) => this.keyword = v,
            onDateFrom: (v: string) => this.dateFrom = v,
            onDateTo: (v: string) => this.dateTo = v
          })

          if (this.myList.length === 0) {
            Column({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.doc_text')).fontSize(50).fontColor(['#D1D1D6'])
              Text('暂无预约记录').fontColor('#8E8E93')
            }
            .width('100%').padding(40)
          } else if (this.filtered().length === 0) {
            Column({ space: 8 }) {
              Text('没有匹配的预约').fontSize(14).fontColor('#8E8E93')
              Text('换个关键字试试').fontSize(12).fontColor('#C7C7CC')
            }
            .width('100%').padding(40)
          } else {
            ForEach(this.filtered().slice(0, this.limit), (item: Appointment) => {
              Column({ space: 10 }) {
                Row() {
                  Text(item.hostName || '未知受访人')
                    .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18181A')
                  Text(statusText(item.status, item.visitDate))
                    .fontSize(12)
                    .padding({ left: 10, right: 10, top: 3, bottom: 3 })
                    .borderRadius(12).backgroundColor('#F1F3F5')
                    .fontColor(statusColor(item.status, item.visitDate))
                }
                .width('100%').justifyContent(FlexAlign.SpaceBetween)

                // 行程状态跟踪：这条预约现在走到哪一步
                StatusTracker({ status: item.status })

                Text('来访时间：' + (item.visitDate || '') + ' ' + (item.visitTimeStart || '')
                  + ' - ' + (item.visitTimeEnd || ''))
                  .fontSize(13).fontColor('#5E5E66').width('100%')

                // 门卫核销后，这里直接写出实际进校、离校时间
                if (item.enterTime) {
                  Text('进校时间：' + this.fmt(item.enterTime))
                    .fontSize(13).fontColor('#007DFF').width('100%')
                  Text('离校时间：' + (item.exitTime ? this.fmt(item.exitTime) : '未离校'))
                    .fontSize(13).fontColor('#007DFF').width('100%')
                }

                Text('访问区域：' + (item.areaName || '-'))
                  .fontSize(13).fontColor('#5E5E66').width('100%')

                Text('来访事由：' + (item.visitReason || '无'))
                  .fontSize(13).fontColor('#5E5E66').width('100%')

                if (item.rejectReason) {
                  Text('拒绝理由：' + item.rejectReason)
                    .fontSize(13).fontColor('#D32F2F').width('100%')
                }

                Row() {
                  Text('查看详情 ›')
                    .fontSize(13).fontColor('#007DFF')
                    .onClick(() => this.openDetail(item.id || 0))
                  Blank()
                  Text('删除').fontSize(13).fontColor('#FF3B30')
                    .padding({ left: 8, right: 2, top: 2, bottom: 2 })
                    .onClick(() => this.confirmDelete(item))
                }
                .width('100%')

                // 只有当天、还没核销的才给出示入口；日期过了就是过期，码也没意义
                if (this.isToday(item.visitDate) && (item.status === 'APPROVED'
                  || item.status === 'INSIDE' || item.status === 'NO_SHOW')) {
                  Divider().color('#F1F3F5')
                  Button('出示通行码')
                    .width('100%').height(40).fontSize(14)
                    .backgroundColor('#007DFF')
                    .onClick(() => this.openCredential(item.id || 0))
                }
              }
              .width('100%').padding(16).backgroundColor(Color.White).borderRadius(16)
              .alignItems(HorizontalAlign.Start)
              .shadow({ radius: 6, color: '#0A000000', offsetX: 0, offsetY: 2 })
            })

            if (this.filtered().length > this.limit) {
              Button('加载更多（还有 ' + (this.filtered().length - this.limit) + ' 条）')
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
