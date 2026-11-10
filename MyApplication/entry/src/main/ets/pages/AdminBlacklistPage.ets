import { NetworkService, BlacklistItem } from '../utils/NetworkService';
import { PageHeader } from './PageHeader';

/**
 * 黑名单管理。管理员工作台点「黑名单」进来。
 * 预约提交时后端已经会拦黑名单，但之前管理员既加不进人也删不掉——
 * 规格里这是管理员的明确职责，这里补齐。
 * 身份证号和手机号至少填一个：两个都不填就没法命中，等于加了个没用的条目。
 */
@Entry
@Component
struct AdminBlacklistPage {
  @State items: BlacklistItem[] = [];
  @State loading: boolean = true;
  /** 查询关键字：手机号 / 身份证号 / 原因 / 操作人，模糊匹配 */
  @State keyword: string = '';

  private filtered(): BlacklistItem[] {
    const k = this.keyword.trim();
    if (!k) {
      return this.items;
    }
    return this.items.filter((item: BlacklistItem) =>
      (item.phone || '').includes(k)
      || (item.idCard || '').includes(k)
      || (item.reason || '').includes(k)
      || (item.createdBy || '').includes(k));
  }

  @State adding: boolean = false;
  @State idCard: string = '';
  @State phone: string = '';
  @State reason: string = '';
  @State saving: boolean = false;

  async aboutToAppear() {
    await this.load();
  }

  async load() {
    const res = await NetworkService.getBlacklist();
    this.items = res.ok && res.data ? res.data : [];
    this.loading = false;
  }

  async submit() {
    if (!this.idCard && !this.phone) {
      this.getUIContext().showAlertDialog({ message: '身份证号和手机号至少填一个' });
      return;
    }
    this.saving = true;
    try {
      const res = await NetworkService.addBlacklist(this.idCard.trim(), this.phone.trim(), this.reason.trim());
      if (res.ok) {
        this.idCard = '';
        this.phone = '';
        this.reason = '';
        this.adding = false;
      }
      this.getUIContext().showAlertDialog({ message: res.message });
      await this.load();
    } finally {
      this.saving = false;
    }
  }

  async doRemove(item: BlacklistItem) {
    const res = await NetworkService.removeBlacklist(item.id);
    this.getUIContext().showAlertDialog({ message: res.message });
    await this.load();
  }

  remove(item: BlacklistItem) {
    this.getUIContext().showAlertDialog({
      title: '移出黑名单',
      message: '确定把 ' + (item.phone || item.idCard) + ' 移出黑名单？移出后该访客可以重新预约。',
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: '确定移出',
        fontColor: '#D32F2F',
        action: () => this.doRemove(item)
      }
    });
  }

  build() {
    Column() {
      PageHeader({ title: '黑名单管理' })

      Scroll() {
        Column({ space: 16 }) {
          Text('被拉黑的访客提交预约时会被后端直接拦下。审批页也会提示命中情况，方便管理员核实。')
            .fontSize(13).fontColor('#8E8E93').width('100%')

          // ---------- 新增 ----------
          if (this.adding) {
            Column({ space: 12 }) {
              Text('拉黑一个访客').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
              TextInput({ placeholder: '身份证号（与手机号至少填一个）', text: this.idCard })
                .onChange((v: string) => this.idCard = v)
                .backgroundColor('#F7F7F7').borderRadius(12)
              TextInput({ placeholder: '手机号', text: this.phone })
                .type(InputType.PhoneNumber)
                .onChange((v: string) => this.phone = v)
                .backgroundColor('#F7F7F7').borderRadius(12)
              TextInput({ placeholder: '拉黑原因，例如：上次来访扰乱秩序', text: this.reason })
                .onChange((v: string) => this.reason = v)
                .backgroundColor('#F7F7F7').borderRadius(12)
              Row({ space: 12 }) {
                Button(this.saving ? '提交中...' : '确认加入')
                  .fontSize(14).height(42).layoutWeight(1)
                  .enabled(!this.saving)
                  .onClick(() => this.submit())
                Button('取消').fontSize(14).height(42).layoutWeight(1)
                  .backgroundColor('#F1F3F5').fontColor('#5E5E66')
                  .onClick(() => this.adding = false)
              }
              .width('100%')
            }
            .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
            .alignItems(HorizontalAlign.Start)
          } else {
            Button('+ 加入黑名单')
              .width('100%').height(48).fontSize(15)
              .backgroundColor('#FFEBEE').fontColor('#D32F2F').borderRadius(24)
              .onClick(() => this.adding = true)
          }

          // ---------- 列表 ----------
          Row() {
            Text('黑名单 (' + this.items.length + ')')
              .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18181A')
          }
          .width('100%')

          TextInput({
            placeholder: '搜索手机号 / 身份证号 / 原因 / 操作人',
            text: this.keyword
          })
            .onChange((v: string) => this.keyword = v)
            .backgroundColor('#F7F7F7').borderRadius(12)

          if (this.loading) {
            Text('加载中...').fontSize(14).fontColor('#8E8E93').padding(30)
          } else if (this.items.length === 0) {
            Column({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.checkmark_shield')).fontSize(50).fontColor(['#D1D1D6'])
              Text('黑名单是空的').fontColor('#8E8E93')
              Text('没有访客被限制入校').fontSize(12).fontColor('#C7C7CC')
            }
            .width('100%').padding(40)
          } else if (this.filtered().length === 0) {
            Column({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.doc_text')).fontSize(44).fontColor(['#D1D1D6'])
              Text('没有匹配的记录').fontColor('#8E8E93')
            }
            .width('100%').padding(40)
          } else {
            ForEach(this.filtered(), (item: BlacklistItem) => {
              Column({ space: 8 }) {
                Row() {
                  Text(item.phone ? item.phone : item.idCard)
                    .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18181A')
                  Text('已拉黑').fontSize(12).fontColor('#D32F2F')
                }
                .width('100%').justifyContent(FlexAlign.SpaceBetween)

                if (item.phone && item.idCard) {
                  Text('身份证号：' + item.idCard).fontSize(13).fontColor('#5E5E66').width('100%')
                }
                Text('原因：' + (item.reason ? item.reason : '未填写'))
                  .fontSize(13).fontColor('#5E5E66').width('100%')
                Text('操作人：' + (item.createdBy ? item.createdBy : '-'))
                  .fontSize(12).fontColor('#8E8E93').width('100%')

                Divider().color('#F1F3F5')

                Button('移出黑名单')
                  .fontSize(13).height(36).width('100%')
                  .backgroundColor('#F1F3F5').fontColor('#5E5E66')
                  .onClick(() => this.remove(item))
              }
              .width('100%').padding(16).backgroundColor(Color.White).borderRadius(16)
              .alignItems(HorizontalAlign.Start)
              .shadow({ radius: 6, color: '#0A000000', offsetX: 0, offsetY: 2 })
            }, (item: BlacklistItem) => item.id.toString())
          }
        }
        .width('92%').padding({ top: 16, bottom: 40 })
      }
      .width('100%').layoutWeight(1).align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }
}
