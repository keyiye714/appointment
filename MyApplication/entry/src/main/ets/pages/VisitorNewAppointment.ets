import { NetworkService, Area, RosterItem } from '../utils/NetworkService';
import { Appointment } from '../models/Appointment';
import { DateField } from './DateField';
import { VisitorAlertBanner } from './VisitorAlertBanner';

/**
 * 访客「发起预约」页签。原来挤在首页表单里，现在单独占一个底部页签。
 * 受访人靠「选楼栋 → 选房间 → 自动带出姓名」，不手打房号——
 * 手填打错一个字，预约就永远推不到受访人那里。
 */
@Component
export struct VisitorNewAppointment {
  /** MainPage 切页签时 +1，这里不用重拉列表，但保持和其他页签一致的入参 */
  @Prop tick: number = 0;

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
  /** 被拉黑就不让填单提交了，横幅也压在表单顶上 */
  @State blocked: boolean = false;
  @State blockedReason: string = '';

  private rooms: RosterItem[] = [];
  private areas: Area[] = [];

  async aboutToAppear() {
    this.visitDate = VisitorNewAppointment.today();
    await this.loadBaseData();
  }

  static today(): string {
    const d = new Date();
    const m = (d.getMonth() + 1).toString().padStart(2, '0');
    const day = d.getDate().toString().padStart(2, '0');
    return `${d.getFullYear()}-${m}-${day}`;
  }

  /** 当前时刻 HH:MM，补零后能直接按字符串比较 */
  static nowHM(): string {
    const d = new Date();
    return d.getHours().toString().padStart(2, '0') + ':' + d.getMinutes().toString().padStart(2, '0');
  }

  /** 选的是今天且时刻已经过去 → 不能预约 */
  private isPast(hm: string): boolean {
    return this.visitDate === VisitorNewAppointment.today() && hm <= VisitorNewAppointment.nowHM();
  }

  /** 点时间框弹时间选择器；当天已过去的时段直接拦下 */
  private pickTime(isStart: boolean) {
    const cur = (isStart ? this.startTime : this.endTime).split(':');
    TimePickerDialog.show({
      selected: new Date(2000, 0, 1, Number(cur[0]) || 0, Number(cur[1]) || 0),
      useMilitaryTime: true,
      onAccept: (v: TimePickerResult) => {
        const hm = v.hour.toString().padStart(2, '0') + ':' + v.minute.toString().padStart(2, '0');
        if (this.isPast(hm)) {
          this.getUIContext().showAlertDialog({
            message: '不能约过去时间（现在是 ' + VisitorNewAppointment.nowHM() + '），请重新选择'
          });
          return;
        }
        if (isStart) {
          if (hm >= this.endTime) {
            this.getUIContext().showAlertDialog({ message: '开始时间需早于结束时间' });
            return;
          }
          this.startTime = hm;
        } else {
          if (hm <= this.startTime) {
            this.getUIContext().showAlertDialog({ message: '结束时间需晚于开始时间' });
            return;
          }
          this.endTime = hm;
        }
      }
    });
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
    if (this.blocked) {
      this.getUIContext().showAlertDialog({
        message: '您的账号存在异常记录'
          + (this.blockedReason ? '（因：' + this.blockedReason + '）' : '')
          + '，无法提交预约，请联系管理员处理'
      });
      return;
    }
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
    // 兜底：填表期间时间过去了，当天已过时段不能提交
    if (this.isPast(this.startTime)) {
      this.getUIContext().showAlertDialog({
        message: '不能约过去时间（现在是 ' + VisitorNewAppointment.nowHM() + '），请重新选择'
      });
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
      this.getUIContext().showAlertDialog({
        message: res.ok ? '预约已提交，等待受访人确认，可在「我的预约」里查看' : res.message
      });
      if (res.ok) {
        this.reason = '';
      }
    } finally {
      this.submitting = false;
    }
  }

  build() {
    Scroll() {
      Column({ space: 14 }) {
        // 拉黑提醒压在表单最上面；blocked 时提交按钮一并禁用
        VisitorAlertBanner({
          onStatus: (blocked: boolean, reason: string): void => {
            this.blocked = blocked;
            this.blockedReason = reason;
          }
        })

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

        DateField({ value: this.visitDate, noPast: true, onPicked: (v: string) => this.visitDate = v })
        this.InputRow('text_book_closed', '来访事由', this.reason, (v: string) => this.reason = v)

        Row({ space: 10 }) {
          this.TimeRow('开始时间', true)
          this.TimeRow('结束时间', false)
        }

        Text('提示：点击时间框选择时段；当天的已过时段（如现在 10 点，9 点档）不能预约。')
          .fontSize(12).fontColor('#8E8E93').width('100%')

        Button(this.submitting ? '提交中...' : (this.blocked ? '账号异常，无法预约' : '提交预约'))
          .width('100%').height(50).backgroundColor(this.blocked ? '#B0B4BA' : '#007DFF').borderRadius(24)
          .enabled(!this.submitting && !this.blocked)
          .onClick(() => this.submit())
      }
      .width('92%').margin({ top: 16, bottom: 40 }).padding(20)
      .backgroundColor(Color.White).borderRadius(20)
      .alignItems(HorizontalAlign.Start)
      .shadow({ radius: 10, color: '#0A000000', offsetX: 0, offsetY: 4 })
    }
    .width('100%').height('100%').align(Alignment.Top)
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

  /** 时间改成点选，不再手填——手填 9:5 这种脏值后端也拦不住。
   *  注意别把 startTime/endTime 当参数传进来：@Builder 对简单类型按值传，
   *  选完时间状态变了这里也不会重渲染，得让 builder 直接读 @State */
  @Builder
  TimeRow(label: string, isStart: boolean) {
    Row({ space: 12 }) {
      SymbolGlyph($r('sys.symbol.clock')).fontSize(20).fontColor(['#888888'])
      Column({ space: 2 }) {
        Text(label).fontSize(11).fontColor('#8E8E93')
        Text(isStart ? this.startTime : this.endTime).fontSize(16).fontColor('#18181A')
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Text('›').fontSize(16).fontColor('#C7C7CC')
    }
    .width('100%').padding(12).backgroundColor('#F7F7F7').borderRadius(12)
    .layoutWeight(1)
    .onClick(() => this.pickTime(isStart))
  }
}
