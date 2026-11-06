import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { fileIo } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { NetworkService, Announcement } from '../utils/NetworkService';
import { PageHeader } from './PageHeader';

/**
 * 公告管理。管理员发布校园通知（闭校、暂停来访之类），
 * 发出去的公告会显示在访客首页的公告栏里。
 */
@Entry
@Component
struct AdminAnnouncementPage {
  @State announcements: Announcement[] = [];
  @State title: string = '';
  @State content: string = '';
  @State posting: boolean = false;
  /** 配图：先传后端拿 id，发布时只带 id */
  @State imageId: number = 0;
  @State imagePreview: string = '';
  @State uploading: boolean = false;

  async aboutToAppear() {
    await this.load();
  }

  async load() {
    const res = await NetworkService.getAnnouncements();
    this.announcements = res.ok && res.data ? res.data : [];
  }

  async publish() {
    if (!this.title.trim()) {
      this.getUIContext().showAlertDialog({ message: '请填写公告标题' });
      return;
    }
    this.posting = true;
    try {
      const res = await NetworkService.postAnnouncement(this.title.trim(), this.content.trim(), this.imageId);
      this.getUIContext().showAlertDialog({ message: res.message || (res.ok ? '公告已发布' : '发布失败') });
      if (res.ok) {
        this.title = '';
        this.content = '';
        this.imageId = 0;
        this.imagePreview = '';
        await this.load();
      }
    } finally {
      this.posting = false;
    }
  }

  /** 从相册挑一张图，读成 base64 传给后端，拿回 imageId 再预览 */
  async pickImage() {
    this.uploading = true;
    try {
      const picker = new photoAccessHelper.PhotoViewPicker();
      const result = await picker.select({
        MIMEType: photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE,
        maxSelectNumber: 1
      });
      if (!result.photoUris || result.photoUris.length === 0) {
        return;
      }
      const uri = result.photoUris[0];
      const file = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
      const size = fileIo.statSync(file.fd).size;
      const buffer = new ArrayBuffer(size);
      fileIo.readSync(file.fd, buffer);
      fileIo.closeSync(file);
      const base64 = new util.Base64Helper().encodeToStringSync(new Uint8Array(buffer));
      const contentType = uri.endsWith('.png') ? 'image/png' : 'image/jpeg';
      const res = await NetworkService.uploadAnnouncementImage(base64, contentType);
      if (!res.ok || !res.data) {
        this.getUIContext().showAlertDialog({ message: res.message || '图片上传失败' });
        return;
      }
      const data = res.data as Record<string, Object>;
      this.imageId = data['id'] as number;
      this.imagePreview = await NetworkService.getAnnouncementImage(this.imageId);
    } catch (e) {
      this.getUIContext().showAlertDialog({ message: '图片选择失败：' + JSON.stringify(e) });
    } finally {
      this.uploading = false;
    }
  }

  async remove(a: Announcement) {    const res = await NetworkService.deleteAnnouncement(a.id);
    if (res.ok) {
      await this.load();
    } else {
      this.getUIContext().showAlertDialog({ message: res.message });
    }
  }

  private shortTime(t: string): string {
    if (!t) return '';
    return t.replace('T', ' ').substring(0, 16);
  }

  build() {
    Column() {
      PageHeader({ title: '公告管理' })

      Scroll() {
        Column({ space: 16 }) {
          // ---------- 发布 ----------
          Column({ space: 12 }) {
            Text('发布新公告').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
            TextInput({ placeholder: '标题，例如「本周五闭校，暂停访客」', text: this.title })
              .onChange((v: string) => this.title = v)
              .backgroundColor('#F7F7F7')
            TextArea({ placeholder: '正文（选填）：具体时间、影响范围、替代安排', text: this.content })
              .onChange((v: string) => this.content = v)
              .backgroundColor('#F7F7F7').height(100)

            // 配图：选好先传到后端，发布时只带 imageId
            if (this.imagePreview) {
              Column({ space: 8 }) {
                Image(this.imagePreview)
                  .width('100%').borderRadius(10).objectFit(ImageFit.Contain)
                Text('移除配图').fontSize(12).fontColor('#FF3B30')
                  .onClick(() => { this.imageId = 0; this.imagePreview = ''; })
              }
              .width('100%')
            } else {
              Button(this.uploading ? '上传中...' : '添加配图（选填）')
                .width('100%').height(42).fontSize(14)
                .backgroundColor('#F7F7F7').fontColor('#007DFF').borderRadius(21)
                .enabled(!this.uploading)
                .onClick(() => this.pickImage())
            }

            Button(this.posting ? '发布中...' : '发布')
              .width('100%').height(46).fontSize(15)
              .enabled(!this.posting)
              .onClick(() => this.publish())
          }
          .width('100%').padding(18).backgroundColor(Color.White).borderRadius(16)
          .alignItems(HorizontalAlign.Start)

          // ---------- 已发布 ----------
          Column({ space: 12 }) {
            Text('已发布（' + this.announcements.length + '）')
              .fontSize(15).fontWeight(FontWeight.Bold).width('100%')

            if (this.announcements.length === 0) {
              Text('还没有公告').fontSize(13).fontColor('#8E8E93').width('100%')
            } else {
              ForEach(this.announcements, (a: Announcement) => {
                Column({ space: 6 }) {
                  Row({ space: 8 }) {
                    Text(a.title).fontSize(15).fontWeight(FontWeight.Bold).layoutWeight(1)
                    Text('删除').fontSize(13).fontColor('#FF3B30')
                      .onClick(() => this.remove(a))
                  }
                  .width('100%')
                  if (a.content) {
                    Text(a.content).fontSize(13).fontColor('#5E5E66').width('100%')
                  }
                  Text(this.shortTime(a.createdAt) + (a.author ? ' · ' + a.author : ''))
                    .fontSize(11).fontColor('#C7C7CC').width('100%')
                }
                .width('100%').padding(14).backgroundColor('#F7F7F7').borderRadius(12)
                .alignItems(HorizontalAlign.Start)
              }, (a: Announcement) => a.id.toString())
            }
          }
          .width('100%').padding(18).backgroundColor(Color.White).borderRadius(16)
          .alignItems(HorizontalAlign.Start)
        }
        .width('92%').padding({ top: 16, bottom: 40 })
      }
      .width('100%').layoutWeight(1).align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }
}
