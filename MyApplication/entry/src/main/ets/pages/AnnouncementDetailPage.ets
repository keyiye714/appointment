import { router } from '@kit.ArkUI';
import { NetworkService, Announcement } from '../utils/NetworkService';
import { PageHeader } from './PageHeader';

/**
 * 公告详情。照校园公告的排版：标签 + 大标题 + 发布信息 + 正文 + 配图。
 * 从首页公告栏点进来，参数只有 id，正文和图片按 id 现拉。
 */
@Entry
@Component
struct AnnouncementDetailPage {
  @State notice: Announcement | null = null;
  @State imageUrl: string = '';
  @State notFound: boolean = false;

  async aboutToAppear() {
    const params = router.getParams() as Record<string, Object>;
    const id = params && params['id'] ? params['id'] as number : 0;
    if (!id) {
      this.notFound = true;
      return;
    }
    const res = await NetworkService.getAnnouncement(id);
    if (!res.ok || !res.data) {
      this.notFound = true;
      return;
    }
    this.notice = res.data;
    if (this.notice.imageId) {
      this.imageUrl = await NetworkService.getAnnouncementImage(this.notice.imageId);
    }
  }

  /** 2026-11-05T16:10:00 → 2026-11-05 16:10 */
  private shortTime(t: string): string {
    if (!t) return '';
    return t.replace('T', ' ').substring(0, 16);
  }

  build() {
    Column() {
      PageHeader({ title: '公告详情' })

      Scroll() {
        Column({ space: 14 }) {
          if (this.notFound) {
            Column({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.doc_text')).fontSize(50).fontColor(['#D8D8DD'])
              Text('公告不存在或已删除').fontSize(14).fontColor('#8E8E93')
            }
            .width('100%').padding({ top: 80 })
          } else if (this.notice) {
            // ---------- 正文卡 ----------
            Column({ space: 14 }) {
              Row() {
                Text('校园通知')
                  .fontSize(11).fontColor('#C25A00')
                  .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                  .backgroundColor('#FFEBDB').borderRadius(6)
                Blank()
                Text(this.shortTime(this.notice.createdAt).substring(0, 10))
                  .fontSize(11).fontColor('#C0C0C6')
              }
              .width('100%')

              Text(this.notice.title)
                .fontSize(25).fontWeight(FontWeight.Bold).fontColor('#18181A')
                .lineHeight(36).width('100%')

              // 发布人 + 时间
              Row({ space: 8 }) {
                Text(this.notice.author ? this.notice.author.substring(0, 1).toUpperCase() : '·')
                  .fontSize(13).fontWeight(FontWeight.Bold).fontColor('#007DFF')
                  .width(28).height(28).borderRadius(14).backgroundColor('#EAF3FF')
                  .textAlign(TextAlign.Center)

                Column({ space: 2 }) {
                  Text(this.notice.author || '管理员').fontSize(13).fontColor('#3A3A3C')
                  Text(this.shortTime(this.notice.createdAt) + ' 发布').fontSize(11).fontColor('#B0B0B6')
                }
                .alignItems(HorizontalAlign.Start)
              }
              .width('100%').padding({ top: 2, bottom: 2 })

              Divider().color('#F0F1F3')

              if (this.notice.content) {
                Text(this.notice.content)
                  .fontSize(15).fontColor('#3A3A3C').lineHeight(28).letterSpacing(0.3).width('100%')
              }

              if (this.imageUrl) {
                Image(this.imageUrl)
                  .width('100%').borderRadius(14)
                  .objectFit(ImageFit.Contain)
                  .margin({ top: 4 })
                  .shadow({ radius: 10, color: '#14000000', offsetX: 0, offsetY: 4 })
              }
            }
            .width('100%').padding({ left: 20, right: 20, top: 20, bottom: 26 })
            .backgroundColor(Color.White).borderRadius(20)
            .alignItems(HorizontalAlign.Start)

            Text('本公告由校园访客管理系统发布')
              .fontSize(11).fontColor('#C0C0C6').width('100%').textAlign(TextAlign.Center)
              .margin({ top: 6 })
          }
        }
        .width('92%').padding({ top: 8, bottom: 40 })
      }
      .width('100%').layoutWeight(1).align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor('#F5F7FA')
  }
}
