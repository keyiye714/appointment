import { router } from '@kit.ArkUI';
import { NetworkService, Area, UserItem } from '../utils/NetworkService';
import { Appointment } from '../models/Appointment';
import { statusText, statusColor } from '../utils/AppointmentStatus';
import { PageHeader } from './PageHeader';
import { DateField } from './DateField';
import { StatusTracker } from './StatusTracker';

/**
 * 详情里的一行。做成 @Component + @Prop 而不是 @Builder——
 * @Builder 传简单类型是按值传，状态变了不会重绘（工作台数字踩过这个坑）。
 */
@Component
struct DetailRow {
  @Prop label: string = '';
  @Prop value: string = '';

  build() {
    Row() {
      Text(this.label).fontSize(13).fontColor('#8E8E93').width(96)
      Text(this.value && this.value !== '' ? this.value : '-')
        .fontSize(14).fontColor('#18181A').layoutWeight(1).textAlign(TextAlign.End)
    }
    .width('100%').padding({ top: 10, bottom: 10 })
  }
}

/**
 * 预约详情。四个角色共用同一个页面，进入时只带预约 id：
 * - 访客/受访人/门卫：只读，能看到这条预约的完整信息
 * - 管理员：可编辑、可删除；带 create=true 进入时是「新增预约」表单
 * 详情统一从后端拉，避免列表和详情两份数据对不上。
 */
@Entry
@Component
struct AppointmentDetailPage {
  @State appointmentId: number = 0;
  @State creating: boolean = false;
  @State editing: boolean = false;
  @State loading: boolean = true;
  @State saving: boolean = false;
  @State confirmDelete: boolean = false;
  @State role: string = '';

  // ---------- 展示用字段 ----------
  @State visitorName: string = '';
  @State visitorPhone: string = '';
  @State visitorIdCard: string = '';
  @State username: string = '';
  @State hostName: string = '';
  @State hostUsername: string = '';
  @State hostPhone: string = '';
  @State dormBuilding: string = '';
  @State dormRoom: string = '';
  @State areaId: number = 0;
  @State areaName: string = '';
  @State visitDate: string = '';
  @State visitTimeStart: string = '';
  @State visitTimeEnd: string = '';
  @State visitReason: string = '';
  @State status: string = '';
  @State rejectReason: string = '';
  @State createdAt: string = '';
  /** 实际进出时间，门卫核销后才会有值 */
  @State enterTime: string = '';
  @State exitTime: string = '';

  // ---------- 编辑用的下拉数据 ----------
  @State areas: Area[] = [];
  @State hosts: UserItem[] = [];
  @State areaOptions: SelectOption[] = [];
  @State hostOptions: SelectOption[] = [];
  @State statusOptions: SelectOption[] = [];
  @State areaIndex: number = 0;
  @State hostIndex: number = 0;
  @State statusIndex: number = 0;
  /** 已完成 / 在校内 / 超时这类状态由门岗决定，编辑时不给改，也不提交 status 字段 */
  @State statusEditable: boolean = true;

  /** 管理员可手动设置的状态。门岗核销产生的 INSIDE/FINISHED 不在其中 */
  private editableStatuses: string[] =
    ['PENDING_HOST', 'PENDING_ADMIN', 'APPROVED', 'REJECTED_HOST', 'REJECTED_ADMIN',
      'CANCELLED', 'EXPIRED', 'NO_SHOW'];

  async aboutToAppear() {
    this.role = AppStorage.get<string>('userRole') || '';
    const params = router.getParams() as Record<string, Object>;
    if (params) {
      this.appointmentId = params['id'] ? params['id'] as number : 0;
      this.creating = (params['create'] as boolean) === true;
    }

    if (this.creating) {
      this.editing = true;
      this.status = 'PENDING_ADMIN';
      this.statusEditable = true;
      this.visitDate = this.today();
      this.visitTimeStart = '09:00';
      this.visitTimeEnd = '17:00';
      this.loading = false;
    }

    if (this.role === 'ADMIN') {
      await this.loadOptions();
    }
    if (!this.creating) {
      await this.loadDetail();
    }
  }

  today(): string {
    const d = new Date();
    const m = d.getMonth() + 1;
    const day = d.getDate();
    return d.getFullYear() + '-' + (m < 10 ? '0' + m : m.toString())
      + '-' + (day < 10 ? '0' + day : day.toString());
  }

  async loadOptions() {
    const areaRes = await NetworkService.getAreas();
    this.areas = areaRes.ok && areaRes.data ? areaRes.data : [];
    const areaArr: SelectOption[] = [];
    this.areas.forEach((a: Area) => {
      const opt: SelectOption = { value: a.name };
      areaArr.push(opt);
    });
    this.areaOptions = areaArr;

    const hostRes = await NetworkService.getUsers('HOST');
    this.hosts = hostRes.ok && hostRes.data ? hostRes.data : [];
    const hostArr: SelectOption[] = [];
    this.hosts.forEach((h: UserItem) => {
      const opt: SelectOption = { value: (h.realName || h.username) + '（' + h.username + '）' };
      hostArr.push(opt);
    });
    this.hostOptions = hostArr;

    const statusArr: SelectOption[] = [];
    this.editableStatuses.forEach((s: string) => {
      const opt: SelectOption = { value: statusText(s) };
      statusArr.push(opt);
    });
    this.statusOptions = statusArr;
  }

  async loadDetail() {
    const res = await NetworkService.getAppointment(this.appointmentId);
    this.loading = false;
    if (!res.ok || !res.data) {
      this.getUIContext().showAlertDialog({ message: res.message || '预约不存在' });
      return;
    }

    const a = res.data;
    this.visitorName = a.visitorName || '';
    this.visitorPhone = a.visitorPhone || '';
    this.visitorIdCard = a.visitorIdCard || '';
    this.username = a.username || '';
    this.hostName = a.hostName || '';
    this.hostUsername = a.hostUsername || '';
    this.hostPhone = a.hostPhone || '';
    this.dormBuilding = a.dormBuilding || '';
    this.dormRoom = a.dormRoom || '';
    this.areaId = a.areaId || 0;
    this.areaName = a.areaName || '';
    this.visitDate = a.visitDate || '';
    this.visitTimeStart = a.visitTimeStart || '';
    this.visitTimeEnd = a.visitTimeEnd || '';
    this.visitReason = a.visitReason || '';
    this.status = a.status || '';
    this.rejectReason = a.rejectReason || '';
    this.createdAt = a.createdAt ? a.createdAt.replace('T', ' ').substring(0, 16) : '';
    this.enterTime = a.enterTime ? a.enterTime.replace('T', ' ') : '';
    this.exitTime = a.exitTime ? a.exitTime.replace('T', ' ') : '';

    // 下拉框定位到当前值
    const areaIdx = this.areas.findIndex((x: Area) => x.id === this.areaId);
    this.areaIndex = areaIdx >= 0 ? areaIdx : 0;
    const hostIdx = this.hosts.findIndex((x: UserItem) => x.username === this.hostUsername);
    this.hostIndex = hostIdx >= 0 ? hostIdx : 0;
    const statusIdx = this.editableStatuses.indexOf(this.status);
    this.statusIndex = statusIdx >= 0 ? statusIdx : 0;
    this.statusEditable = statusIdx >= 0;
  }

  /** 组装提交体。只带编辑需要的字段，其余一律以服务端为准 */
  buildPayload(): Appointment {
    const payload = new Appointment();
    payload.visitorName = this.visitorName;
    payload.visitorPhone = this.visitorPhone;
    payload.visitorIdCard = this.visitorIdCard;
    payload.visitReason = this.visitReason;
    payload.visitDate = this.visitDate;
    payload.visitTimeStart = this.visitTimeStart;
    payload.visitTimeEnd = this.visitTimeEnd;
    payload.areaId = this.areas.length > this.areaIndex ? this.areas[this.areaIndex].id : 0;
    payload.hostUsername = this.hosts.length > this.hostIndex ? this.hosts[this.hostIndex].username : '';
    payload.status = this.statusEditable && this.editableStatuses.length > this.statusIndex
      ? this.editableStatuses[this.statusIndex] : '';
    payload.username = this.username;
    return payload;
  }

  async save() {
    if (!this.visitorName) {
      this.getUIContext().showAlertDialog({ message: '请填写访客姓名' });
      return;
    }
    if (this.hosts.length === 0 || this.areas.length === 0) {
      this.getUIContext().showAlertDialog({ message: '名册或访问区域为空，请先到后台配置' });
      return;
    }

    this.saving = true;
    const payload = this.buildPayload();
    const res = this.creating
      ? await NetworkService.adminCreateAppointment(payload)
      : await NetworkService.adminUpdateAppointment(this.appointmentId, payload);
    this.saving = false;

    this.getUIContext().showAlertDialog({ message: res.ok ? (this.creating ? '已新增预约' : '已保存') : res.message });
    if (res.ok) {
      if (this.creating) {
        router.back();
      } else {
        this.editing = false;
        await this.loadDetail();
      }
    }
  }

  async cancelAppointment() {
    const res = await NetworkService.cancelAppointment(this.appointmentId);
    this.getUIContext().showAlertDialog({ message: res.ok ? '预约已取消' : res.message });
    if (res.ok) {
      await this.loadDetail();
    }
  }

  async remove() {
    const res = await NetworkService.adminDeleteAppointment(this.appointmentId);
    this.confirmDelete = false;
    this.getUIContext().showAlertDialog({ message: res.ok ? '已删除' : res.message });
    if (res.ok) {
      router.back();
    }
  }

  maskIdCard(id: string): string {
    if (!id || id.length < 8) {
      return id || '-';
    }
    return id.substring(0, 4) + '**********' + id.substring(id.length - 4);
  }

  @Builder
  ViewBody() {
    // ---------- 状态 ----------
    Column({ space: 6 }) {
      Row() {
        Text(statusText(this.status)).fontSize(20).fontWeight(FontWeight.Bold)
          .fontColor(statusColor(this.status))
        if (this.createdAt) {
          Text('提交于 ' + this.createdAt).fontSize(12).fontColor('#8E8E93')
        }
      }
      .width('100%').justifyContent(FlexAlign.SpaceBetween)

      if (this.rejectReason) {
        Text('拒绝理由：' + this.rejectReason).fontSize(13).fontColor('#D32F2F').width('100%')
      }

      // 行程走到哪一步，门卫和受访人一眼能看懂
      StatusTracker({ status: this.status })
    }
    .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
    .alignItems(HorizontalAlign.Start)

    // ---------- 进出记录 ----------
    Column({ space: 10 }) {
      Text('进出记录').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
      Row() {
        Text('进校时间').fontSize(14).fontColor('#8E8E93')
        Blank()
        Text(this.enterTime || '未进校')
          .fontSize(16).fontWeight(FontWeight.Bold)
          .fontColor(this.enterTime ? '#007DFF' : '#C7C7CC')
      }
      .width('100%')

      Row() {
        Text('离校时间').fontSize(14).fontColor('#8E8E93')
        Blank()
        Text(this.exitTime || '未离校')
          .fontSize(16).fontWeight(FontWeight.Bold)
          .fontColor(this.exitTime ? '#00B578' : '#C7C7CC')
      }
      .width('100%')

      Text(this.exitTime ? '本次访问已完成' : (this.enterTime ? '访客仍在校内' : '尚未核销进校'))
        .fontSize(12).fontColor('#8E8E93').width('100%')
    }
    .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
    .alignItems(HorizontalAlign.Start)

    // ---------- 访客 ----------
    Column() {
      Text('访客信息').fontSize(15).fontWeight(FontWeight.Bold).width('100%').margin({ bottom: 4 })
      DetailRow({ label: '姓名', value: this.visitorName })
      Divider().color('#F1F3F5')
      DetailRow({ label: '手机号', value: this.visitorPhone })
      Divider().color('#F1F3F5')
      DetailRow({ label: '身份证号', value: this.maskIdCard(this.visitorIdCard) })
      if (this.username) {
        Divider().color('#F1F3F5')
        DetailRow({ label: '登录账号', value: this.username })
      }
    }
    .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
    .alignItems(HorizontalAlign.Start)

    // ---------- 来访 ----------
    Column() {
      Text('来访信息').fontSize(15).fontWeight(FontWeight.Bold).width('100%').margin({ bottom: 4 })
      DetailRow({
        label: '受访人',
        value: this.hostName + (this.hostUsername ? '（' + this.hostUsername + '）' : '')
      })
      Divider().color('#F1F3F5')
      DetailRow({ label: '受访人电话', value: this.hostPhone })
      Divider().color('#F1F3F5')
      DetailRow({ label: '受访人住处', value: (this.dormBuilding || '') + ' ' + (this.dormRoom || '') })
      Divider().color('#F1F3F5')
      DetailRow({ label: '访问区域', value: this.areaName })
      Divider().color('#F1F3F5')
      DetailRow({
        label: '来访时间',
        value: this.visitDate + ' ' + this.visitTimeStart + ' - ' + this.visitTimeEnd
      })
      Divider().color('#F1F3F5')
      DetailRow({ label: '来访事由', value: this.visitReason })
    }
    .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
    .alignItems(HorizontalAlign.Start)

    // ---------- 操作 ----------
    if (this.role === 'ADMIN') {
      Row({ space: 12 }) {
        Button('编辑')
          .fontSize(15).height(46).layoutWeight(1)
          .backgroundColor('#007DFF').borderRadius(23)
          .onClick(() => this.editing = true)
        if (this.confirmDelete) {
          Button('确认删除')
            .fontSize(15).height(46).layoutWeight(1)
            .backgroundColor('#D32F2F').borderRadius(23)
            .onClick(() => this.remove())
        } else {
          Button('删除')
            .fontSize(15).height(46).layoutWeight(1)
            .backgroundColor('#FFEBEE').fontColor('#D32F2F').borderRadius(23)
            .onClick(() => this.confirmDelete = true)
        }
      }
      .width('100%')

      if (this.confirmDelete) {
        Button('取消删除')
          .width('100%').height(40).fontSize(14)
          .backgroundColor('#F1F3F5').fontColor('#5E5E66').borderRadius(20)
          .onClick(() => this.confirmDelete = false)
      }
    } else if (this.role === 'VISITOR'
      && (this.status === 'PENDING_HOST' || this.status === 'PENDING_ADMIN')) {
      Button('取消预约')
        .width('100%').height(46).fontSize(15)
        .backgroundColor('#FFEBEE').fontColor('#D32F2F').borderRadius(23)
        .onClick(() => this.cancelAppointment())
    }
  }

  @Builder
  EditBody() {
    Column({ space: 10 }) {
      Text('访客信息').fontSize(15).fontWeight(FontWeight.Bold).width('100%')

      TextInput({ placeholder: '访客姓名', text: this.visitorName })
        .onChange((v: string) => this.visitorName = v)
        .backgroundColor('#F7F7F7')
      TextInput({ placeholder: '手机号', text: this.visitorPhone })
        .type(InputType.PhoneNumber)
        .onChange((v: string) => this.visitorPhone = v)
        .backgroundColor('#F7F7F7')
      TextInput({ placeholder: '身份证号', text: this.visitorIdCard })
        .onChange((v: string) => this.visitorIdCard = v)
        .backgroundColor('#F7F7F7')
      TextInput({ placeholder: '来访事由', text: this.visitReason })
        .onChange((v: string) => this.visitReason = v)
        .backgroundColor('#F7F7F7')
    }
    .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
    .alignItems(HorizontalAlign.Start)

    Column({ space: 10 }) {
      Text('来访安排').fontSize(15).fontWeight(FontWeight.Bold).width('100%')

      if (this.hostOptions.length > 0) {
        Select(this.hostOptions)
          .selected(this.hostIndex)
          .value(this.hosts.length > this.hostIndex ? this.hosts[this.hostIndex].username : '选择受访人')
          .onSelect((index: number) => this.hostIndex = index)
          .width('100%')
      }
      if (this.areaOptions.length > 0) {
        Select(this.areaOptions)
          .selected(this.areaIndex)
          .value(this.areas.length > this.areaIndex ? this.areas[this.areaIndex].name : '选择访问区域')
          .onSelect((index: number) => this.areaIndex = index)
          .width('100%')
      }

      DateField({ value: this.visitDate, noPast: true, onPicked: (v: string) => this.visitDate = v })
      Row({ space: 10 }) {
        TextInput({ placeholder: '开始 HH:mm', text: this.visitTimeStart })
          .onChange((v: string) => this.visitTimeStart = v)
          .backgroundColor('#F7F7F7').layoutWeight(1)
        TextInput({ placeholder: '结束 HH:mm', text: this.visitTimeEnd })
          .onChange((v: string) => this.visitTimeEnd = v)
          .backgroundColor('#F7F7F7').layoutWeight(1)
      }
      .width('100%')

      if (this.statusEditable && this.statusOptions.length > 0) {
        Text('预约状态').fontSize(13).fontColor('#8E8E93').width('100%')
        Select(this.statusOptions)
          .selected(this.statusIndex)
          .value(statusText(this.editableStatuses[this.statusIndex]))
          .onSelect((index: number) => this.statusIndex = index)
          .width('100%')
      }
      Text('受访人的姓名、电话、住处以账号为准')
        .fontSize(12).fontColor('#8E8E93').width('100%')
    }
    .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
    .alignItems(HorizontalAlign.Start)

    Row({ space: 12 }) {
      Button(this.saving ? '保存中...' : '保存')
        .fontSize(15).height(46).layoutWeight(1)
        .backgroundColor('#007DFF').borderRadius(23)
        .enabled(!this.saving)
        .onClick(() => this.save())
      if (!this.creating) {
        Button('取消编辑')
          .fontSize(15).height(46).layoutWeight(1)
          .backgroundColor('#F1F3F5').fontColor('#5E5E66').borderRadius(23)
          .onClick(() => this.editing = false)
      }
    }
    .width('100%')
  }

  build() {
    Column() {
      PageHeader({ title: this.creating ? '新增预约' : (this.editing ? '编辑预约' : '预约详情') })

      Scroll() {
        Column({ space: 16 }) {
          if (this.loading) {
            Text('加载中...').fontSize(14).fontColor('#8E8E93').padding(40)
          } else if (this.editing) {
            this.EditBody()
          } else {
            this.ViewBody()
          }
        }
        .width('92%').padding({ top: 16, bottom: 40 })
      }
      .width('100%').layoutWeight(1).align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }
}
