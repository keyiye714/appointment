import { router, promptAction } from '@kit.ArkUI';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { NetworkService, Announcement } from '../utils/NetworkService';
import { PageHeader } from './PageHeader';

/**
 * 公告管理。管理员发布校园通知（闭校、暂停来访之类），
 * 发出去的公告会显示在访客首页的公告栏里。
 * 页内分两个导航：发新公告 / 已发布（可搜索、点进详情、删除）。
 */
@Entry
@Component
struct AdminAnnouncementPage {
  /** 页内导航：0 发新公告 / 1 已发布 */
  @State tab: number = 0;
  @State announcements: Announcement[] = [];
  /** 已发布列表的搜索关键字，命中标题或正文 */
  @State keyword: string = '';
  @State title: string = '';
  @State content: string = '';
  @State posting: boolean = false;
  /** 配图：先传后端拿 id，发布时只带 id */
  @State imageId: number = 0;
  @State imagePreview: string = '';
  @State uploading: boolean = false;
  /** 项目文件夹候选图列表与展开状态 */
  @State localImages: string[] = [];
  @State showLocalImages: boolean = false;
  /** 后端实际读取的配图目录，由 /local-images 返回，不在前端写死 */
  @State localDir: string = '';

  async aboutToAppear() {
    await this.load();
  }

  async load() {
    const res = await NetworkService.getAnnouncements();
    this.announcements = res.ok && res.data ? res.data : [];
  }

  private filtered(): Announcement[] {
    const k = this.keyword.trim();
    if (!k) {
      return this.announcements;
    }
    return this.announcements.filter((a: Announcement) =>
      (a.title || '').includes(k) || (a.content || '').includes(k)
      || (a.author || '').includes(k));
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
        this.tab = 1;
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
      await this.uploadImageBuffer(new Uint8Array(buffer),
        uri.endsWith('.png') ? 'image/png' : 'image/jpeg');
    } catch (e) {
      this.getUIContext().showAlertDialog({ message: '图片选择失败：' + JSON.stringify(e) });
    } finally {
      this.uploading = false;
    }
  }

  /**
   * 微信式：跳系统文件选择器挑图片（文件管理里的 jpg/png 都能选）。
   * 相册选图走 pickImage()，两者最终都进 uploadImageBuffer。
   */
  async pickFromFiles() {
    this.uploading = true;
    try {
      const docPicker = new picker.DocumentViewPicker();
      const uris: string[] = await docPicker.select({
        maxSelectNumber: 1,
        fileSuffixFilters: ['.jpg', '.jpeg', '.png', '.webp']
      });
      if (!uris || uris.length === 0) {
        return;
      }
      const uri = uris[0];
      const file = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
      const size = fileIo.statSync(file.fd).size;
      const buffer = new ArrayBuffer(size);
      fileIo.readSync(file.fd, buffer);
      fileIo.closeSync(file);
      const lower = uri.toLowerCase();
      const type = lower.endsWith('.png') ? 'image/png'
        : lower.endsWith('.webp') ? 'image/webp' : 'image/jpeg';
      await this.uploadImageBuffer(new Uint8Array(buffer), type);
    } catch (e) {
      // 用户取消选择也会抛异常，不当错误处理
      console.error('[ANNOUNCE] 文件选图未完成: ' + JSON.stringify(e));
    } finally {
      this.uploading = false;
    }
  }

  /** 点「上传图片」：微信式弹出来源选择，相册或文件 */
  async chooseImageSource(): Promise<void> {
    promptAction.showActionMenu({
      title: '选择图片来源',
      buttons: [
        { text: '从相册选择', color: '#007DFF' },
        { text: '从文件选择', color: '#007DFF' },
        { text: '从项目文件夹选择', color: '#007DFF' }
      ]
    }).then((res: promptAction.ActionMenuSuccessResponse): void => {
      if (res.index === 0) {
        this.pickImage();
      } else if (res.index === 1) {
        this.pickFromFiles();
      } else if (res.index === 2) {
        this.pickFromProjectFolder();
      }
    });
  }

  /** 从电脑的项目文件夹选图：后端代读本机目录，展开成内联列表挑选 */
  async pickFromProjectFolder(): Promise<void> {
    this.uploading = true;
    try {
      const res = await NetworkService.getLocalImages();
      if (!res.ok || !res.data) {
        this.getUIContext().showAlertDialog({ message: res.message || '读不到项目文件夹' });
        return;
      }
      const names = res.data['images'] as Array<string>;
      const dirText = (res.data['dir'] as string) || '项目根目录下的 announcement_images 文件夹';
      this.localDir = dirText;
      if (!names || names.length === 0) {
        this.getUIContext().showAlertDialog({
          message: '文件夹是空的。把图片放到：' + dirText + ' 再试。'
        });
        return;
      }
      this.localImages = names;
      this.showLocalImages = true;
    } catch (e) {
      console.error('[ANNOUNCE] 项目文件夹选图未完成: ' + JSON.stringify(e));
    } finally {
      this.uploading = false;
    }
  }

  /** 选中项目文件夹里的一张图，导入成配图 */
  async useLocalImage(name: string): Promise<void> {
    this.uploading = true;
    try {
      const importRes = await NetworkService.importLocalImage(name);
      if (!importRes.ok || !importRes.data) {
        this.getUIContext().showAlertDialog({ message: importRes.message || '导入失败' });
        return;
      }
      const data = importRes.data as Record<string, Object>;
      this.imageId = data['id'] as number;
      this.imagePreview = await NetworkService.getAnnouncementImage(this.imageId);
      this.showLocalImages = false;
    } finally {
      this.uploading = false;
    }
  }

  /** 把图片字节 base64 后传后端，成功则记录 imageId 并预览 */
  private async uploadImageBuffer(bytes: Uint8Array, contentType: string) {
    const base64 = new util.Base64Helper().encodeToStringSync(bytes);
    const res = await NetworkService.uploadAnnouncementImage(base64, contentType);
    if (!res.ok || !res.data) {
      this.getUIContext().showAlertDialog({ message: res.message || '图片上传失败' });
      return;
    }
    const data = res.data as Record<string, Object>;
    this.imageId = data['id'] as number;
    this.imagePreview = await NetworkService.getAnnouncementImage(this.imageId);
  }

  async remove(a: Announcement) {
    this.getUIContext().showAlertDialog({
      title: '删除这条公告？',
      message: '「' + a.title + '」删除后访客首页立即消失，不可恢复。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '删除',
        fontColor: '#D32F2F',
        action: async () => {
          const res = await NetworkService.deleteAnnouncement(a.id);
          if (res.ok) {
            await this.load();
          } else {
            this.getUIContext().showAlertDialog({ message: res.message });
          }
        }
      }
    });
  }

  openDetail(a: Announcement) {
    const params: Record<string, number> = { 'id': a.id };
    router.pushUrl({ url: 'pages/AnnouncementDetailPage', params: params });
  }

  private shortTime(t: string): string {
    if (!t) return '';
    return t.replace('T', ' ').substring(0, 16);
  }

  @Builder
  NavBtn(label: string, index: number) {
    Text(label)
      .fontSize(14).fontWeight(this.tab === index ? FontWeight.Bold : FontWeight.Normal)
      .fontColor(this.tab === index ? '#007DFF' : '#5E5E66')
      .textAlign(TextAlign.Center)
      .layoutWeight(1).height(36)
      .backgroundColor(this.tab === index ? Color.White : Color.Transparent)
      .borderRadius(11)
      .onClick(() => this.tab = index)
  }

  build() {
    Column() {
      PageHeader({ title: '公告管理' })

      // 页内导航：发新公告 / 已发布
      Row() {
        this.NavBtn('发新公告', 0)
        this.NavBtn('已发布', 1)
      }
      .width('92%').margin({ top: 12 }).padding(4)
      .backgroundColor('#ECEFF3').borderRadius(14)

      Scroll() {
        Column({ space: 16 }) {
          if (this.tab === 0) {
            // ---------- 发新公告 ----------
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
                Button(this.uploading ? '上传中...' : '上传图片')
                  .width('100%').height(42).fontSize(14)
                  .backgroundColor('#F7F7F7').fontColor('#007DFF').borderRadius(21)
                  .enabled(!this.uploading)
                  .onClick(() => this.chooseImageSource())

                // 项目文件夹候选图：后端代读电脑上的 announcement_images 目录
                if (this.showLocalImages) {
                  Column({ space: 8 }) {
                    Row() {
                      Text('项目文件夹里的图片（' + this.localImages.length + '）')
                        .fontSize(13).fontWeight(FontWeight.Bold)
                      Blank()
                      Text('收起').fontSize(12).fontColor('#8E8E93')
                        .onClick(() => this.showLocalImages = false)
                    }
                    .width('100%')
                    ForEach(this.localImages, (n: string) => {
                      Row() {
                        SymbolGlyph($r('sys.symbol.picture')).fontSize(18).fontColor(['#007DFF'])
                        Text(n).fontSize(13).fontColor('#18181A').layoutWeight(1)
                          .margin({ left: 8 })
                        Text('用这张 ›').fontSize(12).fontColor('#007DFF')
                      }
                      .width('100%').padding(10)
                      .backgroundColor(Color.White).borderRadius(10)
                      .onClick(() => this.useLocalImage(n))
                    }, (n: string) => n)
                    Text('往电脑的 ' + (this.localDir || 'announcement_images') + ' 里加图，这里就会显示')
                      .fontSize(11).fontColor('#C7C7CC').width('100%')
                  }
                  .width('100%').padding(12).backgroundColor('#F7F7F7').borderRadius(12)
                }
              }

              Button(this.posting ? '发布中...' : '发布')
                .width('100%').height(46).fontSize(15)
                .enabled(!this.posting)
                .onClick(() => this.publish())
            }
            .width('100%').padding(18).backgroundColor(Color.White).borderRadius(16)
            .alignItems(HorizontalAlign.Start)
          } else {
            // ---------- 已发布 ----------
            Column({ space: 12 }) {
              Row() {
                Text('已发布（' + this.announcements.length + '）')
                  .fontSize(15).fontWeight(FontWeight.Bold)
              }
              .width('100%')

              TextInput({ placeholder: '搜索标题 / 正文 / 发布人', text: this.keyword })
                .onChange((v: string) => this.keyword = v)
                .backgroundColor('#F7F7F7').borderRadius(12)

              if (this.announcements.length === 0) {
                Text('还没有公告').fontSize(13).fontColor('#8E8E93').width('100%')
              } else if (this.filtered().length === 0) {
                Column({ space: 10 }) {
                  SymbolGlyph($r('sys.symbol.doc_text')).fontSize(44).fontColor(['#D1D1D6'])
                  Text('没有匹配的公告').fontSize(13).fontColor('#8E8E93')
                }
                .width('100%').padding(30)
              } else {
                ForEach(this.filtered(), (a: Announcement) => {
                  Column({ space: 6 }) {
                    Row({ space: 8 }) {
                      Text(a.title).fontSize(15).fontWeight(FontWeight.Bold)
                        .fontColor('#18181A').layoutWeight(1)
                      Text('删除').fontSize(13).fontColor('#FF3B30')
                        .padding({ left: 8, right: 2, top: 2, bottom: 2 })
                        .onClick(() => this.remove(a))
                    }
                    .width('100%')
                    if (a.content) {
                      Text(a.content).fontSize(13).fontColor('#5E5E66')
                        .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                        .width('100%')
                    }
                    Row() {
                      Text(this.shortTime(a.createdAt) + (a.author ? ' · ' + a.author : ''))
                        .fontSize(11).fontColor('#C7C7CC')
                      Blank()
                      Text('查看详情 ›').fontSize(12).fontColor('#007DFF')
                    }
                    .width('100%')
                  }
                  .width('100%').padding(14).backgroundColor('#F7F7F7').borderRadius(12)
                  .alignItems(HorizontalAlign.Start)
                  .onClick(() => this.openDetail(a))
                }, (a: Announcement) => a.id.toString() + (a.title || ''))
              }
            }
            .width('100%').padding(18).backgroundColor(Color.White).borderRadius(16)
            .alignItems(HorizontalAlign.Start)
          }
        }
        .width('92%').padding({ top: 16, bottom: 40 })
      }
      .width('100%').layoutWeight(1).align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }
}
