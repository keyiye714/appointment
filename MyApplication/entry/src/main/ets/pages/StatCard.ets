import { router } from '@kit.ArkUI';

/**
 * 概览数字卡片。管理员工作台和门卫首页都用它。
 * 必须是 @Component 而不是 @Builder —— @Builder 传简单类型是**按值传递**，
 * 状态变了卡片里的数字不会跟着刷，会一直停在初始值（踩过：管理员首页四个数字全是 0，
 * 但日志显示请求全都成功了）。要响应更新就得走 @Prop。
 * url 为空表示这张卡片不可点。
 */
@Component
export struct StatCard {
  @Prop label: string = '';
  @Prop value: string = '';
  @Prop color: string = '#007DFF';
  @Prop url: string = '';

  build() {
    Column({ space: 6 }) {
      Text(this.value).fontSize(30).fontWeight(FontWeight.Bold).fontColor(this.color)
      Text(this.label).fontSize(13).fontColor('#8E8E93')
    }
    .layoutWeight(1).padding(18).backgroundColor(Color.White).borderRadius(16)
    .alignItems(HorizontalAlign.Center)
    .shadow({ radius: 6, color: '#0A000000', offsetX: 0, offsetY: 2 })
    .onClick(() => {
      if (this.url) {
        router.pushUrl({ url: this.url });
      }
    })
  }
}
