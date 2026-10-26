import { NetworkService, Area } from '../utils/NetworkService';
import { PageHeader } from './PageHeader';

/**
 * 访问区域维护。管理员工作台点「访问区域」进来。
 * 访客预约时那个区域下拉就是这份数据，代码里不写死任何区域名。
 */
@Entry
@Component
struct AdminAreaPage {
  @State areas: Area[] = [];
  @State newName: string = '';
  @State newOrder: string = '99';

  async aboutToAppear() {
    await this.load();
  }

  onPageShow() {
    this.load();
  }

  async load() {
    const res = await NetworkService.getAllAreas();
    this.areas = res.ok && res.data ? res.data : [];
  }

  async add() {
    if (!this.newName) {
      this.getUIContext().showAlertDialog({ message: '请填写区域名称' });
      return;
    }
    const res = await NetworkService.createArea(this.newName, this.newOrder || '99');
    this.getUIContext().showAlertDialog({ message: res.ok ? '已新增' : res.message });
    if (res.ok) {
      this.newName = '';
      await this.load();
    }
  }

  async toggle(area: Area) {
    const res = await NetworkService.updateArea(
      area.id, area.name, area.enabled ? 'false' : 'true', area.sortOrder.toString());
    if (!res.ok) {
      this.getUIContext().showAlertDialog({ message: res.message });
    }
    await this.load();
  }

  async remove(area: Area) {
    const res = await NetworkService.deleteArea(area.id);
    this.getUIContext().showAlertDialog({ message: res.ok ? '已删除' : res.message });
    await this.load();
  }

  build() {
    Column() {
      PageHeader({ title: '访问区域' })

      Scroll() {
        Column({ space: 16 }) {
          Column({ space: 12 }) {
            Text('新增区域').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
            TextInput({ placeholder: '区域名称，例如：体育馆', text: this.newName })
              .onChange((v: string) => this.newName = v)
              .backgroundColor('#F7F7F7')
            TextInput({ placeholder: '排序值（越小越靠前）', text: this.newOrder })
              .type(InputType.Number)
              .onChange((v: string) => this.newOrder = v)
              .backgroundColor('#F7F7F7')
            Button('添加').width('100%').height(44)
              .onClick(() => this.add())
          }
          .width('100%').padding(18).backgroundColor(Color.White).borderRadius(16)
          .alignItems(HorizontalAlign.Start)

          Text('已有区域（访客端下拉框就是这份数据）')
            .fontSize(13).fontColor('#8E8E93').width('100%')

          ForEach(this.areas, (area: Area) => {
            Row({ space: 12 }) {
              Column({ space: 4 }) {
                Text(area.name).fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18181A')
                Text('排序 ' + area.sortOrder + '　' + (area.enabled ? '已启用' : '已停用'))
                  .fontSize(12).fontColor(area.enabled ? '#00B578' : '#8E8E93')
              }
              .alignItems(HorizontalAlign.Start).layoutWeight(1)

              Button(area.enabled ? '停用' : '启用')
                .fontSize(13).height(36)
                .backgroundColor(area.enabled ? '#FFF4E5' : '#E8F5E9')
                .fontColor(area.enabled ? '#FF9500' : '#00B578')
                .onClick(() => this.toggle(area))

              Button('删除')
                .fontSize(13).height(36)
                .backgroundColor('#FFEBEE').fontColor('#D32F2F')
                .onClick(() => this.remove(area))
            }
            .width('100%').padding(16).backgroundColor(Color.White).borderRadius(16)
          })
        }
        .width('92%').padding({ top: 16, bottom: 40 })
      }
      .width('100%').layoutWeight(1).align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }
}
