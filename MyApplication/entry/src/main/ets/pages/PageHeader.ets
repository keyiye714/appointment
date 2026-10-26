import { router } from '@kit.ArkUI';

/**
 * 二级页面的顶栏：左边返回箭头 + 标题。
 * 管理员工作台点进来的那几个页面（审批 / 名册 / 区域 / 工单 / 系统）共用，
 * 免得每个页面各写一遍。
 */
@Component
export struct PageHeader {
  @Prop title: string = '';

  build() {
    Row({ space: 2 }) {
      SymbolGlyph($r('sys.symbol.chevron_left'))
        .fontSize(26).fontColor(['#18181A'])
        .padding({ right: 10, top: 6, bottom: 6 })
        .onClick(() => router.back())
      Text(this.title).fontSize(22).fontWeight(FontWeight.Bold).fontColor('#18181A')
    }
    .width('92%').margin({ top: 44, bottom: 6 })
  }
}
