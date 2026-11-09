import { NetworkService, BookingRules } from '../utils/NetworkService';
import { PageHeader } from './PageHeader';

/**
 * 预约时间设置：管理员配置哪些日子暂停预约。
 * - 按星期：勾选「周六」则每周六都约不了（比如例行闭校）；
 * - 按日期：指定某几天禁约（比如考试周、临时活动）。
 * 保存后访客提交预约时后端直接拦截，并在公告里说明原因（公告在「公告管理」发）。
 */
@Entry
@Component
struct AdminBookingRulePage {
  /** 勾选的禁约星期，1=周一 … 7=周日 */
  @State closedWeekdays: Set<number> = new Set<number>();
  /** 禁约的具体日期 yyyy-MM-dd */
  @State closedDates: string[] = [];
  @State newDate: string = '';
  @State loading: boolean = true;
  @State saving: boolean = false;
  @State updatedBy: string = '';
  @State updatedAt: string = '';

  private readonly weekLabels: string[] = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

  async aboutToAppear() {
    await this.load();
  }

  async load() {
    const res = await NetworkService.getBookingRules();
    if (res.ok && res.data) {
      const weekdays = (res.data.closedWeekdays || '')
        .split(',').map((v: string) => Number(v.trim())).filter((v: number) => v >= 1 && v <= 7);
      this.closedWeekdays = new Set<number>(weekdays);
      this.closedDates = (res.data.closedDates || '')
        .split(',').map((v: string) => v.trim()).filter((v: string) => v.length > 0);
      this.updatedBy = res.data.updatedBy || '';
      this.updatedAt = (res.data.updatedAt || '').replace('T', ' ').substring(0, 16);
    }
    this.loading = false;
  }

  private toggleWeek(day: number) {
    const next = new Set<number>(this.closedWeekdays);
    if (next.has(day)) {
      next.delete(day);
    } else {
      next.add(day);
    }
    this.closedWeekdays = next;
  }

  private addDate() {
    const d = this.newDate.trim();
    if (!/^\d{4}-\d{2}-\d{2}$/.test(d)) {
      this.getUIContext().showAlertDialog({ message: '日期格式应为 yyyy-MM-dd，例如 2026-11-14' });
      return;
    }
    if (this.closedDates.includes(d)) {
      this.getUIContext().showAlertDialog({ message: '该日期已在列表里' });
      return;
    }
    const next = this.closedDates.slice();
    next.push(d);
    next.sort();
    this.closedDates = next;
    this.newDate = '';
  }

  private removeDate(d: string) {
    this.closedDates = this.closedDates.filter((v: string) => v !== d);
  }

  async save() {
    if (this.saving) {
      return;
    }
    const weekdays = Array.from(this.closedWeekdays).sort().join(',');
    const dates = this.closedDates.join(',');
    this.saving = true;
    try {
      const res = await NetworkService.saveBookingRules(weekdays, dates);
      this.getUIContext().showAlertDialog({ message: res.ok ? '预约时间设置已保存，访客提交预约时即生效' : (res.message || '保存失败') });
      await this.load();
    } finally {
      this.saving = false;
    }
  }

  build() {
    Column() {
      PageHeader({ title: '预约时间设置' })

      Scroll() {
        Column({ space: 16 }) {
          Text('被禁约的日期，访客提交预约时会被后端直接拦下。记得在「公告管理」里同步发一条说明，让访客知道原因。')
            .fontSize(13).fontColor('#8E8E93').width('100%')

          // ---------- 按星期 ----------
          Column({ space: 12 }) {
            Text('每周固定禁约').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
            Text('勾选后，每周的这些天都不能提交预约。例如勾「周六」= 每周六闭校。')
              .fontSize(12).fontColor('#8E8E93').width('100%')
            Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
              ForEach(this.weekLabels, (label: string, idx: number) => {
                Text(label)
                  .fontSize(14)
                  .fontColor(this.closedWeekdays.has(idx + 1) ? Color.White : '#18181A')
                  .backgroundColor(this.closedWeekdays.has(idx + 1) ? '#007DFF' : '#F1F3F5')
                  .padding({ left: 14, right: 14, top: 8, bottom: 8 })
                  .borderRadius(16)
                  .margin({ right: 10, bottom: 8 })
                  .onClick(() => this.toggleWeek(idx + 1))
              }, (label: string) => label)
            }
            .width('100%')
          }
          .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
          .alignItems(HorizontalAlign.Start)

          // ---------- 按日期 ----------
          Column({ space: 12 }) {
            Text('指定日期禁约').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
            Row({ space: 10 }) {
              TextInput({ placeholder: '日期 yyyy-MM-dd，如 2026-11-14', text: this.newDate })
                .onChange((v: string) => this.newDate = v)
                .layoutWeight(1)
                .backgroundColor('#F7F7F7').borderRadius(12)
              Button('添加')
                .height(40)
                .backgroundColor('#007DFF')
                .onClick(() => this.addDate())
            }
            .width('100%')

            ForEach(this.closedDates, (d: string) => {
              Row() {
                Text(d).fontSize(14).fontColor('#18181A').layoutWeight(1)
                Text('删除').fontSize(13).fontColor('#FF3B30').padding(4)
                  .onClick(() => this.removeDate(d))
              }
              .width('100%')
              .padding({ top: 10, bottom: 10 })
              .border({ width: { bottom: 1 }, color: { bottom: '#F1F3F5' } })
            }, (d: string) => d)

            if (this.closedDates.length === 0) {
              Text('还没有指定禁约日期').fontSize(13).fontColor('#8E8E93').width('100%')
            }
          }
          .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
          .alignItems(HorizontalAlign.Start)

          // ---------- 保存 ----------
          Button(this.saving ? '保存中…' : '保存设置')
            .width('100%').height(48).fontSize(15)
            .backgroundColor('#007DFF')
            .enabled(!this.saving)
            .onClick(() => this.save())

          if (this.updatedAt) {
            Text(`上次修改：${this.updatedAt} · ${this.updatedBy}`)
              .fontSize(12).fontColor('#8E8E93').width('100%')
          }
        }
        .width('92%').padding({ top: 8, bottom: 40 })
      }
      .width('100%').height('100%').align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }
}
