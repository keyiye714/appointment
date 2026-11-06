/**
 * 日期选择行：点一下弹日历，值固定是 yyyy-MM-dd。
 * 手打日期会出 `2026-11-6` 这种月/日不补零的格式，后端 Jackson 解析 LocalDate 直接报
 * "Text '2026-11-6' could not be parsed at index 8"，所以日期一律从日历取。
 */
function fmtDate(d: Date): string {
  const m = (d.getMonth() + 1).toString().padStart(2, '0');
  const day = d.getDate().toString().padStart(2, '0');
  return `${d.getFullYear()}-${m}-${day}`;
}

/** 解析失败时退回今天，日历总得有个选中项 */
function parseDate(s: string): Date {
  const p = s.split('-');
  if (p.length !== 3) {
    return new Date();
  }
  const y = parseInt(p[0], 10);
  const m = parseInt(p[1], 10);
  const d = parseInt(p[2], 10);
  if (isNaN(y) || isNaN(m) || isNaN(d)) {
    return new Date();
  }
  return new Date(y, m - 1, d);
}

@Component
export struct DateField {
  @Prop value: string = '';
  /** 新建预约时不允许翻到过去；查询筛选要能选历史日期，所以默认放开 */
  @Prop noPast: boolean = false;
  onPicked: (v: string) => void = () => {};

  build() {
    Row({ space: 12 }) {
      SymbolGlyph($r('sys.symbol.calendar')).fontSize(20).fontColor(['#888888'])
      Text(this.value).fontSize(16).fontColor('#182431').layoutWeight(1)
    }
    .width('100%').padding(12).backgroundColor('#F7F7F7').borderRadius(12)
    .onClick(() => {
      this.getUIContext().showDatePickerDialog({
        start: this.noPast ? new Date() : new Date(2020, 0, 1),
        end: new Date(2099, 11, 31),
        selected: parseDate(this.value),
        onDateAccept: (d: Date) => {
          this.onPicked(fmtDate(d));
        }
      });
    })
  }
}
