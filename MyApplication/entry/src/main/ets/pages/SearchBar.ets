import { DateField } from './DateField';

/**
 * 各记录页统一的查询条：关键字模糊搜索 + 可选日期区间 + 命中条数。
 * 六个列表页（访客预约、受访人访客记录、门卫进出记录、全部预约、工单、日志）
 * 各抄一遍太费劲，抽出来一处改全都跟上。
 * 过滤本身仍在各页做——每页能匹配的字段不一样。
 */
@Component
export struct SearchBar {
  @Prop keyword: string = '';
  @Prop dateFrom: string = '';
  @Prop dateTo: string = '';
  @Prop placeholder: string = '搜索';
  /** 命中条数，-1 表示不显示（空列表时别写「共 0 条符合条件」） */
  @Prop matched: number = -1;

  onKeyword: (v: string) => void = () => {};
  onDateFrom: (v: string) => void = () => {};
  onDateTo: (v: string) => void = () => {};

  @State showDate: boolean = false;

  private filtering(): boolean {
    return !!this.keyword || !!this.dateFrom || !!this.dateTo;
  }

  build() {
    Column({ space: 10 }) {
      Row({ space: 8 }) {
        SymbolGlyph($r('sys.symbol.magnifyingglass')).fontSize(18).fontColor(['#8E8E93'])
        TextInput({ text: this.keyword, placeholder: this.placeholder })
          .layoutWeight(1).height(40).fontSize(14)
          .backgroundColor(Color.Transparent).padding(0)
          .onChange((v: string) => this.onKeyword(v))
        Text(this.showDate ? '收起' : '按时间')
          .fontSize(13).fontColor('#007DFF')
      }
      .width('100%').padding({ left: 14, right: 14 })
      .backgroundColor(Color.White).borderRadius(20)
      .onClick(() => this.showDate = !this.showDate)

      if (this.showDate) {
        Row({ space: 8 }) {
          Column({ space: 4 }) {
            Text('起始日期').fontSize(11).fontColor('#8E8E93')
            DateField({ value: this.dateFrom, onPicked: (v: string) => this.onDateFrom(v) })
          }
          .layoutWeight(1).alignItems(HorizontalAlign.Start)

          Column({ space: 4 }) {
            Text('结束日期').fontSize(11).fontColor('#8E8E93')
            DateField({ value: this.dateTo, onPicked: (v: string) => this.onDateTo(v) })
          }
          .layoutWeight(1).alignItems(HorizontalAlign.Start)
        }
        .width('100%')
      }

      if (this.filtering()) {
        Row({ space: 8 }) {
          if (this.matched >= 0) {
            Text('共 ' + this.matched + ' 条符合条件').fontSize(12).fontColor('#8E8E93')
          }
          Blank()
          Text('清空筛选').fontSize(12).fontColor('#007DFF')
            .onClick(() => {
              this.onKeyword('');
              this.onDateFrom('');
              this.onDateTo('');
            })
        }
        .width('100%')
      }
    }
    .width('100%').alignItems(HorizontalAlign.Start)
  }
}

/** 日期区间判断，各页共用。yyyy-MM-dd 字符串比较等价于日期比较 */
export function inDateRange(d: string, from: string, to: string): boolean {
  if (from && d < from) {
    return false;
  }
  if (to && d > to) {
    return false;
  }
  return true;
}
