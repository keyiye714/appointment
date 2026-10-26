/**
 * 一组数字里的单个指标格：大号数字 + 下面一行小字说明。
 * 必须做成 @Component + @Prop，不能用 @Builder —— @Builder 传简单类型是按值传递，
 * 值后来变了不会重渲染（踩过：门卫核销进门后「校内人数」变 1 了，
 * 同一屏里 @Builder 画的「今日进校」还是 0）。
 * 门卫 / 受访人 / 访客 / 统计页四处共用。
 */
@Component
export struct MetricCell {
  @Prop label: string = '';
  /** 传字符串而不是 number：调用方 toString() 一下，省得 @Prop 类型五花八门 */
  @Prop value: string = '';
  @Prop color: string = '#18181A';
  /** 上下留白，统计页那种密集排布可以调小 */
  @Prop pad: number = 12;

  build() {
    Column({ space: 4 }) {
      Text(this.value).fontSize(22).fontWeight(FontWeight.Bold).fontColor(this.color)
      Text(this.label).fontSize(12).fontColor('#8E8E93')
    }
    .layoutWeight(1).padding({ top: this.pad, bottom: this.pad })
    .alignItems(HorizontalAlign.Center)
  }
}
