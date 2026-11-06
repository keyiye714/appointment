import { NetworkService, RosterItem } from '../utils/NetworkService';
import { PageHeader } from './PageHeader';

/**
 * 名册维护。管理员工作台点「名册维护」进来。
 * 这份名单是整个预约链路的源头——访客预约时能选到谁，完全由它决定。
 */
@Entry
@Component
struct AdminRosterPage {
  @State roster: RosterItem[] = [];
  /** 筛选：空串表示看全部楼栋 */
  @State filter: string = '';
  /** 查找关键字：姓名 / 编号 / 楼栋 / 房间号，任一命中 */
  @State keyword: string = '';
  /** 筛选下拉的选项：从名册里已有的楼栋去重，在 load 里算好 */
  @State buildingOptions: SelectOption[] = [{ value: '全部楼栋' }];

  @State adding: boolean = false;
  @State newCode: string = '';
  @State newName: string = '';
  @State newType: string = 'STUDENT';
  @State newBuilding: string = '';
  @State newRoom: string = '';

  /** 正在编辑哪条，0 表示没有。编号是登录账号，不跟着改 */
  @State editingId: number = 0;
  @State editName: string = '';
  @State editType: string = 'STUDENT';
  @State editBuilding: string = '';
  @State editRoom: string = '';

  async aboutToAppear() {
    await this.load();
  }

  onPageShow() {
    this.load();
  }

  async load() {
    const res = await NetworkService.getAllRoster();
    this.roster = res.ok && res.data ? res.data : [];

    const opts: SelectOption[] = [{ value: '全部楼栋' }];
    const seen: string[] = [];
    this.roster.forEach((r: RosterItem) => {
      if (r.building && seen.indexOf(r.building) < 0) {
        seen.push(r.building);
        const opt: SelectOption = { value: r.building };
        opts.push(opt);
      }
    });
    this.buildingOptions = opts;
  }

  shown(): RosterItem[] {
    const k = this.keyword.trim();
    return this.roster.filter((r: RosterItem) => {
      const hitBuilding = !this.filter || r.building === this.filter;
      const hitKeyword = !k ||
        (r.name || '').includes(k) ||
        (r.code || '').includes(k) ||
        (r.building || '').includes(k) ||
        (r.room || '').includes(k);
      return hitBuilding && hitKeyword;
    });
  }

  registeredCount(): number {
    let n = 0;
    this.roster.forEach((r: RosterItem) => {
      if (r.registered) {
        n++;
      }
    });
    return n;
  }

  async add() {
    if (!this.newCode || !this.newName) {
      this.getUIContext().showAlertDialog({ message: '编号和姓名必填' });
      return;
    }
    const res = await NetworkService.createRoster(
      this.newCode, this.newName, this.newType, this.newBuilding, this.newRoom);
    this.getUIContext().showAlertDialog({ message: res.ok ? '已添加到名册' : res.message });
    if (res.ok) {
      this.newCode = '';
      this.newName = '';
      this.newRoom = '';
      this.adding = false;
      await this.load();
    }
  }

  async remove(item: RosterItem) {
    const res = await NetworkService.deleteRoster(item.id);
    this.getUIContext().showAlertDialog({ message: res.ok ? '已删除' : res.message });
    await this.load();
  }

  startEdit(item: RosterItem) {
    this.editingId = item.id;
    this.editName = item.name || '';
    this.editType = item.type === 'STAFF' ? 'STAFF' : 'STUDENT';
    this.editBuilding = item.building || '';
    this.editRoom = item.room || '';
  }

  async saveEdit() {
    if (!this.editName) {
      this.getUIContext().showAlertDialog({ message: '姓名不能为空' });
      return;
    }
    const res = await NetworkService.updateRoster(
      this.editingId, this.editName, this.editType, this.editBuilding, this.editRoom);
    this.getUIContext().showAlertDialog({ message: res.ok ? '已保存' : res.message });
    if (res.ok) {
      this.editingId = 0;
      await this.load();
    }
  }

  build() {
    Column() {
      PageHeader({ title: '名册维护' })

      Scroll() {
        Column({ space: 16 }) {
          Column({ space: 12 }) {
            Row() {
              Text('共 ' + this.roster.length + ' 人')
                .fontSize(15).fontWeight(FontWeight.Bold).fontColor('#18181A')
              Text('已注册 ' + this.registeredCount() + ' 人')
                .fontSize(13).fontColor('#8E8E93')
            }
            .width('100%').justifyContent(FlexAlign.SpaceBetween)

            Row({ space: 10 }) {
              TextInput({ placeholder: '查找姓名 / 编号 / 住址', text: this.keyword })
                .onChange((v: string) => this.keyword = v)
                .backgroundColor('#F7F7F7').layoutWeight(1)
              if (this.keyword) {
                Text('清除')
                  .fontSize(13).fontColor('#007DFF')
                  .onClick(() => this.keyword = '')
              }
            }
            .width('100%')

            Select(this.buildingOptions)
              .value(this.filter || '全部楼栋')
              .width('100%')
              .onSelect((index: number, value: string) => {
                this.filter = index === 0 ? '' : value;
              })

            if (this.keyword || this.filter) {
              Text('筛选出 ' + this.shown().length + ' 人')
                .fontSize(12).fontColor('#8E8E93').width('100%')
            }
          }
          .width('100%').padding(18).backgroundColor(Color.White).borderRadius(16)
          .alignItems(HorizontalAlign.Start)

          if (this.adding) {
            Column({ space: 12 }) {
              Text('添加人员').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
              TextInput({ placeholder: '学号 / 工号（注册时的账号就是它）', text: this.newCode })
                .onChange((v: string) => this.newCode = v).backgroundColor('#F7F7F7')
              TextInput({ placeholder: '姓名', text: this.newName })
                .onChange((v: string) => this.newName = v).backgroundColor('#F7F7F7')
              Row({ space: 10 }) {
                ForEach(['STUDENT', 'STAFF'], (t: string) => {
                  Text(t === 'STAFF' ? '教职工' : '学生')
                    .fontSize(13)
                    .padding({ left: 16, right: 16, top: 7, bottom: 7 })
                    .borderRadius(16)
                    .backgroundColor(this.newType === t ? '#007DFF' : '#F1F3F5')
                    .fontColor(this.newType === t ? Color.White : '#5E5E66')
                    .onClick(() => this.newType = t)
                }, (t: string) => t)
              }
              .width('100%')
              Row({ space: 12 }) {
                TextInput({
                  placeholder: this.newType === 'STAFF' ? '办公楼，例如 行政楼' : '宿舍楼，例如 A栋',
                  text: this.newBuilding
                })
                  .onChange((v: string) => this.newBuilding = v)
                  .backgroundColor('#F7F7F7').layoutWeight(1)
                TextInput({
                  placeholder: this.newType === 'STAFF' ? '办公室号' : '宿舍号',
                  text: this.newRoom
                })
                  .onChange((v: string) => this.newRoom = v)
                  .backgroundColor('#F7F7F7').layoutWeight(1)
              }
              .width('100%')

              Text('加进来只是占个位置，本人还得用这个编号注册账号，访客才投递得到他。')
                .fontSize(12).fontColor('#8E8E93').width('100%')

              Row({ space: 12 }) {
                Button('添加').fontSize(14).height(40).layoutWeight(1)
                  .onClick(() => this.add())
                Button('取消').fontSize(14).height(40).layoutWeight(1)
                  .backgroundColor('#F1F3F5').fontColor('#5E5E66')
                  .onClick(() => this.adding = false)
              }
              .width('100%')
            }
            .width('100%').padding(18).backgroundColor(Color.White).borderRadius(16)
            .alignItems(HorizontalAlign.Start)
          } else {
            Button('添加人员')
              .width('100%').height(44)
              .onClick(() => this.adding = true)
          }

          if (this.shown().length === 0) {
            Column({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.person')).fontSize(50).fontColor(['#D1D1D6'])
              Text(this.keyword || this.filter ? '没有匹配的人员' : '名册里还没有人').fontColor('#8E8E93')
            }
            .width('100%').padding(40)
          } else {
            ForEach(this.shown(), (item: RosterItem) => {
              Column({ space: 8 }) {
                Row() {
                  Row({ space: 8 }) {
                    Text(item.name || '未命名')
                      .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18181A')
                    Text(item.type === 'STAFF' ? '教职工' : '学生')
                      .fontSize(11)
                      .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                      .borderRadius(8).backgroundColor('#EAF3FF').fontColor('#007DFF')
                  }
                  Text(item.registered ? '已注册' : '未注册')
                    .fontSize(12).fontColor(item.registered ? '#00B578' : '#FF9500')
                }
                .width('100%').justifyContent(FlexAlign.SpaceBetween)

                Text('编号 ' + (item.code || '-') + '　'
                  + (item.building || '未分配') + ' ' + (item.room || ''))
                  .fontSize(13).fontColor('#5E5E66').width('100%')

                // 已注册的人不给删——账号还在，删了名册会对不上（后端也会拦）
                if (this.editingId === item.id) {
                  TextInput({ placeholder: '姓名', text: this.editName })
                    .onChange((v: string) => this.editName = v).backgroundColor('#F7F7F7')
                  Row({ space: 10 }) {
                    ForEach(['STUDENT', 'STAFF'], (t: string) => {
                      Text(t === 'STAFF' ? '教职工' : '学生')
                        .fontSize(12)
                        .padding({ left: 14, right: 14, top: 6, bottom: 6 })
                        .borderRadius(14)
                        .backgroundColor(this.editType === t ? '#007DFF' : '#F1F3F5')
                        .fontColor(this.editType === t ? Color.White : '#5E5E66')
                        .onClick(() => this.editType = t)
                    }, (t: string) => 'e' + t)
                  }
                  .width('100%')
                  Row({ space: 12 }) {
                    TextInput({
                      placeholder: this.editType === 'STAFF' ? '办公楼' : '宿舍楼',
                      text: this.editBuilding
                    })
                      .onChange((v: string) => this.editBuilding = v)
                      .backgroundColor('#F7F7F7').layoutWeight(1)
                    TextInput({
                      placeholder: this.editType === 'STAFF' ? '办公室号' : '宿舍号',
                      text: this.editRoom
                    })
                      .onChange((v: string) => this.editRoom = v)
                      .backgroundColor('#F7F7F7').layoutWeight(1)
                  }
                  .width('100%')
                  Row({ space: 12 }) {
                    Button('保存').fontSize(13).height(36).layoutWeight(1)
                      .onClick(() => this.saveEdit())
                    Button('取消').fontSize(13).height(36).layoutWeight(1)
                      .backgroundColor('#F1F3F5').fontColor('#5E5E66')
                      .onClick(() => this.editingId = 0)
                  }
                  .width('100%')
                } else {
                  Row({ space: 12 }) {
                    Button('编辑资料')
                      .fontSize(12).height(32).layoutWeight(1)
                      .backgroundColor('#E8F1FF').fontColor('#007DFF')
                      .onClick(() => this.startEdit(item))
                    if (!item.registered) {
                      Button('移出名册')
                        .fontSize(12).height(32).layoutWeight(1)
                        .backgroundColor('#FFEBEE').fontColor('#D32F2F')
                        .onClick(() => this.remove(item))
                    }
                  }
                  .width('100%')
                }
              }
              .width('100%').padding(16).backgroundColor(Color.White).borderRadius(16)
              .alignItems(HorizontalAlign.Start)
            })
          }
        }
        .width('92%').padding({ top: 16, bottom: 40 })
      }
      .width('100%').layoutWeight(1).align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }
}
