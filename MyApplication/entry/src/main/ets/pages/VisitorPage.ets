import { NetworkService, Area, RosterItem } from '../utils/NetworkService';
import { Appointment } from '../models/Appointment';
import { MetricCell } from './MetricCell';

/**
 * 访客首页。作为 MainPage 的「首页」页签嵌入，顶栏与退出登录由外壳统一提供。
 * 受访人靠「选楼栋 → 选房间 → 自动带出姓名」，不再手打房号——
 * 手填打错一个字，预约就永远推不到受访人那里。
 * 访问区域由访客自选，跟受访人住哪没关系（住 A 栋也可能约在操场见）。
 */
@Component
export struct VisitorPage {
  /**
   * MainPage 切页签、从子页面返回时 +1。
   * @Component 上的 onPageShow 不生效，靠这个刷新概览数字。
   */
  @Prop @Watch('onTick') tick: number = 0;

  @State buildingOptions: SelectOption[] = [];
  @State roomOptions: SelectOption[] = [];
  @State areaOptions: SelectOption[] = [];

  @State selectedBuilding: string = '';
  @State selectedRoomIndex: number = -1;
  @State selectedAreaIndex: number = -1;

  @State visitDate: string = '';
  @State startTime: string = '09:00';
  @State endTime: string = '17:00';
  @State reason: string = '';
  @State submitting: boolean = false;

  /** 我自己的预约，只用来数概览 */
  @State mine: Appointment[] = [];

  private rooms: RosterItem[] = [];
  private areas: Area[] = [];

  async aboutToAppear() {
    this.visitDate = VisitorPage.today();
    await this.loadBaseData();
    await this.loadOverview();
  }

  onTick() {
    this.loadOverview();
  }

  async loadOverview() {
    const res = await NetworkService.getMyAppointments();
    this.mine = res.ok && res.data ? res.data : [];
  }

  countOf(status: string): number {
    return this.mine.filter((a: Appointment) => a.status === status).length;
  }

  /** 还能取通行码的条数，进校前最关心的就是这个 */
  usableCount(): number {
    return this.countOf('APPROVED') + this.countOf('INSIDE');
  }

  static today(): string {
    const d = new Date();
    const m = (d.getMonth() + 1).toString().padStart(2, '0');
    const day = d.getDate().toString().padStart(2, '0');
    return `${d.getFullYear()}-${m}-${day}`;
  }

  async loadBaseData() {
    const buildings = await NetworkService.getBuildings();
    if (buildings.ok && buildings.data) {
      this.buildingOptions = buildings.data.map((b: string) => {
        const opt: SelectOption = { value: b };
        return opt;
      });
    }

    const areas = await NetworkService.getAreas();
    if (areas.ok && areas.data) {
      this.areas = areas.data;
      this.areaOptions = areas.data.map((a: Area) => {
        const opt: SelectOption = { value: a.name };
        return opt;
      });
    }
  }

  async onBuildingSelected(building: string) {
    this.selectedBuilding = building;
    this.selectedRoomIndex = -1;
    this.roomOptions = [];

    const rooms = await NetworkService.getRooms(building);
    if (rooms.ok && rooms.data) {
      this.rooms = rooms.data;
      // 下拉里直接显示「房间号 姓名」，选中即带出受访人
      this.roomOptions = rooms.data.map((r: RosterItem) => {
        const opt: SelectOption = { value: r.room + '  ' + r.name };
        return opt;
      });
    }
  }

  async submit() {
    if (this.selectedRoomIndex < 0) {
      this.getUIContext().showAlertDialog({ message: '请选择要访问的人' });
      return;
    }
    if (this.selectedAreaIndex < 0) {
      this.getUIContext().showAlertDialog({ message: '请选择访问区域' });
      return;
    }
    if (!this.reason) {
      this.getUIContext().showAlertDialog({ message: '请填写来访事由' });
      return;
    }

    const host = this.rooms[this.selectedRoomIndex];
    const area = this.areas[this.selectedAreaIndex];

    // 名册上的人不一定都有账号，没账号的收不到预约，别让他白填一遍
    if (!host.username) {
      this.getUIContext().showAlertDialog({ message: '该人员尚未注册账号，暂时无法接收预约' });
      return;
    }

    const app = new Appointment();
    app.hostUsername = host.username;
    app.hostName = host.name;
    app.dormBuilding = host.building;
    app.dormRoom = host.room;
    app.areaId = area.id;
    app.visitDate = this.visitDate;
    app.visitTimeStart = this.startTime;
    app.visitTimeEnd = this.endTime;
    app.visitReason = this.reason;

    this.submitting = true;
    try {
      const res = await NetworkService.submitAppointment(app);
      // 提交完不在这里刷列表——「我的预约」已经是另一个页签了，切过去会自己拉
      this.getUIContext().showAlertDialog({
        message: res.ok ? '预约已提交，等待受访人确认，可在「我的预约」里查看' : res.message
      });
      if (res.ok) {
        this.reason = '';
        await this.loadOverview();
      }
    } finally {
      this.submitting = false;
    }
  }

  build() {
    Column() {
      Scroll() {
        Column({ space: 16 }) {
          // ---------- 我的预约概览 ----------
          Column({ space: 12 }) {
            Row() {
              MetricCell({ label: '待受访人确认', value: this.countOf('PENDING_HOST').toString(), color: '#FF9500' })
              MetricCell({ label: '待管理员审批', value: this.countOf('PENDING_ADMIN').toString(), color: '#FF9500' })
              MetricCell({ label: '可通行', value: this.usableCount().toString(), color: '#00B578' })
            }
            .width('100%')
            Divider().color('#F1F3F5')
            Row() {
              MetricCell({ label: '已完成', value: this.countOf('FINISHED').toString(), color: '#8E8E93' })
              MetricCell({ label: '未到访', value: this.countOf('NO_SHOW').toString(), color: '#8E8E93' })
              MetricCell({
                label: '被拒绝',
                value: (this.countOf('REJECTED_HOST') + this.countOf('REJECTED_ADMIN')).toString(),
                color: '#D32F2F'
              })
            }
            .width('100%')
            Text('「可通行」的预约在「我的预约」页签里能取动态通行码，进校时给门卫看。')
              .fontSize(12).fontColor('#8E8E93').width('100%')
          }
          .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
          .alignItems(HorizontalAlign.Start)

          // ---------- 预约表单 ----------
          Column({ space: 14 }) {
            Text('发起新预约').fontSize(16).fontWeight(FontWeight.Bold).width('100%')

            // 楼栋
            Row({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.house')).fontSize(20).fontColor(['#888888'])
              Select(this.buildingOptions)
                .value(this.selectedBuilding || '请选择楼栋')
                .layoutWeight(1)
                .onSelect((_i: number, value: string) => this.onBuildingSelected(value))
            }
            .width('100%').padding({ left: 16, right: 0 }).backgroundColor('#F7F7F7').borderRadius(12)

            // 房间 → 带出姓名
            Row({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.person')).fontSize(20).fontColor(['#888888'])
              Select(this.roomOptions)
                .value(this.selectedRoomIndex >= 0 && this.rooms[this.selectedRoomIndex]
                  ? this.rooms[this.selectedRoomIndex].room + '  ' + this.rooms[this.selectedRoomIndex].name
                  : '请选择房间（选中即带出姓名）')
                .layoutWeight(1)
                .enabled(this.roomOptions.length > 0)
                .onSelect((index: number) => { this.selectedRoomIndex = index })
            }
            .width('100%').padding({ left: 16, right: 0 }).backgroundColor('#F7F7F7').borderRadius(12)

            // 受访人确认显示
            if (this.selectedRoomIndex >= 0 && this.rooms[this.selectedRoomIndex]) {
              Row({ space: 8 }) {
                SymbolGlyph($r('sys.symbol.checkmark_circle_fill')).fontSize(16).fontColor(['#00B578'])
                Text('受访人：' + this.rooms[this.selectedRoomIndex].name
                  + '（' + this.rooms[this.selectedRoomIndex].building + ' '
                  + this.rooms[this.selectedRoomIndex].room + '）')
                  .fontSize(13).fontColor('#00B578')
              }
              .width('100%').padding(10).backgroundColor('#E8F5E9').borderRadius(10)
            }

            // 访问区域
            Row({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.map')).fontSize(20).fontColor(['#888888'])
              Select(this.areaOptions)
                .value(this.selectedAreaIndex >= 0 && this.areas[this.selectedAreaIndex]
                  ? this.areas[this.selectedAreaIndex].name
                  : '请选择访问区域')
                .layoutWeight(1)
                .onSelect((index: number) => { this.selectedAreaIndex = index })
            }
            .width('100%').padding({ left: 16, right: 0 }).backgroundColor('#F7F7F7').borderRadius(12)

            this.InputRow('calendar', '来访日期 (YYYY-MM-DD)', this.visitDate, (v: string) => this.visitDate = v)
            this.InputRow('text_book_closed', '来访事由', this.reason, (v: string) => this.reason = v)

            Row({ space: 10 }) {
              this.InputRow('clock', '开始时间', this.startTime, (v: string) => this.startTime = v, 1)
              this.InputRow('clock', '结束时间', this.endTime, (v: string) => this.endTime = v, 1)
            }

            Text('提示：时段表示什么时候到校，最晚结束时间 17:30；进校后可待到 18:00 闭校前。')
              .fontSize(12).fontColor('#8E8E93').width('100%')

            Button(this.submitting ? '提交中...' : '提交预约')
              .width('100%').height(50).backgroundColor('#007DFF').borderRadius(24)
              .enabled(!this.submitting)
              .onClick(() => this.submit())
          }
          .width('100%').padding(20).backgroundColor(Color.White).borderRadius(20)
          .alignItems(HorizontalAlign.Start)
          .shadow({ radius: 10, color: '#0A000000', offsetX: 0, offsetY: 4 })

        }
        .width('92%').padding({ top: 16, bottom: 40 })
      }
      .width('100%').layoutWeight(1).align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }

  @Builder
  InputRow(icon: string, placeholder: string, text: string, onChange: (v: string) => void, weight: number = 0) {
    Row({ space: 12 }) {
      SymbolGlyph($r(`sys.symbol.${icon}`)).fontSize(20).fontColor(['#888888'])
      TextInput({ placeholder: placeholder, text: text })
        .onChange(onChange)
        .backgroundColor(Color.Transparent).padding(0).layoutWeight(1)
    }
    .width('100%').padding(12).backgroundColor('#F7F7F7').borderRadius(12)
    .layoutWeight(weight > 0 ? weight : 0)
  }
}
