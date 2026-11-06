import { router } from '@kit.ArkUI';
import { NetworkService, Announcement } from '../utils/NetworkService';

/**
 * 校园公告栏。管理员发布，四种角色的首页都能看到——
 * 闭校、暂停来访这类通知得让所有人都知道，不只是访客。
 * limit > 0 时只显示最新的几条，免得把首页的操作区挤下去。
 */
@Component
export struct AnnouncementBoard {
  @Prop @Watch('onTick') tick: number = 0;
  /** 0 = 全部显示 */
  @Prop limit: number = 0;
  /** 没有公告时是否显示空态（访客首页显示，其他角色直接不占位置） */
  @Prop showEmpty: boolean = false;

  @State list: Announcement[] = [];

  async aboutToAppear() {
    await this.load();
  }

  onTick() {
    this.load();
  }

  async load() {
    const res = await NetworkService.getAnnouncements();
    this.list = res.ok && res.data ? res.data : [];
  }

  private shown(): Announcement[] {
    return this.limit > 0 ? this.list.slice(0, this.limit) : this.list;
  }

  /** 2026-11-05T16:10:00 → 11-05 16:10 */
  private shortTime(t: string): string {
    if (!t) return '';
    return t.replace('T', ' ').substring(5, 16);
  }

  private openDetail(id: number) {
    const params: Record<string, number> = { 'id': id };
    router.pushUrl({ url: 'pages/AnnouncementDetailPage', params: params });
  }

  build() {
    Column({ space: 12 }) {
      // 标题行：左侧竖色条，右侧条数
      Row({ space: 8 }) {
        Column().width(3).height(15).borderRadius(2).backgroundColor('#FF9500')
        Text('校园公告').fontSize(17).fontWeight(FontWeight.Bold).fontColor('#18181A')
        Blank()
        if (this.list.length > 0) {
          Text((this.limit > 0 && this.list.length > this.limit
            ? '最新 ' + this.limit + ' / 共 ' + this.list.length + ' 条'
            : '共 ' + this.list.length + ' 条'))
            .fontSize(11).fontColor('#B0B0B6')
        }
      }
      .width('100%')

      if (this.list.length === 0) {
        if (this.showEmpty) {
          Column({ space: 10 }) {
            SymbolGlyph($r('sys.symbol.doc_text')).fontSize(40).fontColor(['#D8D8DD'])
            Text('暂无公告').fontSize(14).fontColor('#8E8E93')
            Text('闭校、暂停来访等通知会显示在这里').fontSize(12).fontColor('#C7C7CC')
          }
          .width('100%').padding({ top: 36, bottom: 36 })
          .backgroundColor(Color.White).borderRadius(18)
        }
      } else {
        ForEach(this.shown(), (a: Announcement) => {
          Column({ space: 8 }) {
            Row({ space: 8 }) {
              Text('通知')
                .fontSize(11).fontColor('#C25A00')
                .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                .backgroundColor('#FFEBDB').borderRadius(6)
              Blank()
              Text(this.shortTime(a.createdAt)).fontSize(11).fontColor('#B0B0B6')
            }
            .width('100%')

            Text(a.title)
              .fontSize(17).fontWeight(FontWeight.Medium).fontColor('#18181A')
              .lineHeight(25).width('100%')
              .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })

            if (a.content) {
              Text(a.content)
                .fontSize(13).fontColor('#7C7C82').lineHeight(21).width('100%')
                .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
            }

            Divider().color('#F2F3F5').margin({ top: 2 })

            Row({ space: 6 }) {
              Text(a.author ? a.author + ' 发布' : '').fontSize(11).fontColor('#A8A8AE')
              Blank()
              Text('查看全文').fontSize(12).fontColor('#5E5E66')
              Text('›').fontSize(13).fontColor('#B0B0B6')
            }
            .width('100%')
          }
          .width('100%').padding(16).backgroundColor(Color.White).borderRadius(16)
          .alignItems(HorizontalAlign.Start)
          .shadow({ radius: 16, color: '#14000000', offsetX: 0, offsetY: 6 })
          .onClick(() => this.openDetail(a.id))
        }, (a: Announcement) => a.id.toString())
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }
}
