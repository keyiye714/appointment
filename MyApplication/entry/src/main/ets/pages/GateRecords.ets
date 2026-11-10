import { router } from '@kit.ArkUI';
import { scanBarcode, scanCore } from '@kit.ScanKit';
import { abilityAccessCtrl, Permissions } from '@kit.AbilityKit';
import { NetworkService, AccessRecord } from '../utils/NetworkService';
import { SearchBar, inDateRange } from './SearchBar';
import { MetricCell } from './MetricCell';

/**
 * 门卫的「进出记录」页签。原来核销在首页，首页改成公告栏后搬到这里。
 * 现在拆成页内两个导航：核销页（核销 + 实时概况 + 超时处置 + 异常上报）
 * 和记录页（筛选 + 历史列表），核销是高频动作、翻历史是低频动作，混在一屏
 * 两边都得滚很久。
 */
@Component
export struct GateRecords {
  /** MainPage 每次切页签就 +1，用来触发重新拉取 */
  @Prop @Watch('onTick') tick: number = 0;

  /** 页内导航：0 核销 / 1 记录 */
  @State tab: number = 0;

  @State records: AccessRecord[] = [];
  /** 一屏 20 条，多的点「加载更多」 */
  @State limit: number = 20;

  // ---------- 核销 ----------
  @State code: string = '';
  @State gateName: string = '';
  @State resultMsg: string = '请确认通行码后操作';
  @State resultOk: boolean = false;
  @State busy: boolean = false;
  @State insideCount: number = 0;
  @State overdueCount: number = 0;
  /** 超时未离校的访客，可以直接在这里补登记离校 */
  @State overdue: AccessRecord[] = [];

  /** 异常上报输入区是否展开 */
  @State reporting: boolean = false;
  @State exceptionDesc: string = '';
  /** 上报关联的访客（从在校/超时名单里选），-1 表示不关联 */
  @State linkIndex: number = -1;
  /** 查询：关键字 + 来访日期区间 */
  @State keyword: string = '';
  @State dateFrom: string = '';
  @State dateTo: string = '';

  /** 模糊匹配：访客、受访人、区域、门岗、操作员、状态、时间，命中任一即可 */
  private filtered(): AccessRecord[] {
    const k = this.keyword.trim();
    return this.records.filter((r: AccessRecord) => {
      const hit = !k ||
        (r.visitorName || '').includes(k) ||
        (r.hostName || '').includes(k) ||
        (r.areaName || '').includes(k) ||
        (r.gateName || '').includes(k) ||
        (r.operatorName || '').includes(k) ||
        (r.visitDate || '').includes(k) ||
        (r.enterTime || '').includes(k) ||
        (r.exitTime || '').includes(k) ||
        this.statusText(r.status).includes(k);
      return hit && inDateRange(r.visitDate || '', this.dateFrom, this.dateTo);
    });
  }

  async aboutToAppear() {
    this.gateName = AppStorage.get<string>('realName') || '门岗';
    await this.loadList();
  }

  onTick() {
    this.loadList();
  }

  async loadList() {
    const res = await NetworkService.getGateRecords();
    this.records = res.ok && res.data ? res.data : [];
    // 轮询会反复走这里，limit 不能重置，否则「加载更多」10 秒后被折回去

    const ov = await NetworkService.getGateOverview();
    if (ov.ok && ov.data) {
      this.insideCount = ov.data.insideCount;
      this.overdueCount = ov.data.overdueCount;
      this.overdue = ov.data.overdue ? ov.data.overdue : [];
    }
  }

  fmt(t: string): string {
    if (!t) {
      return '-';
    }
    return t.replace('T', ' ').substring(0, 16);
  }

  openDetail(appointmentId: number) {
    if (!appointmentId) {
      return;
    }
    const params: Record<string, number> = { 'id': appointmentId };
    router.pushUrl({ url: 'pages/AppointmentDetailPage', params: params });
  }

  statusText(status: string): string {
    if (status === 'INSIDE') return '校内';
    if (status === 'EXITED') return '已离校';
    if (status === 'OVERDUE') return '超时未离校';
    return status || '-';
  }

  statusColor(status: string): string {
    if (status === 'INSIDE') return '#007DFF';
    if (status === 'OVERDUE') return '#D32F2F';
    return '#8E8E93';
  }

  async handleAction(action: string) {
    if (!this.code) {
      this.resultMsg = '通行码不能为空';
      this.resultOk = false;
      return;
    }
    this.busy = true;
    try {
      const res = await NetworkService.verify(this.code, action, this.gateName);
      this.resultMsg = res.message;
      this.resultOk = res.ok;
      this.getUIContext().showAlertDialog({ message: res.message });
      if (res.ok) {
        this.code = '';
        await this.loadList();
      }
    } finally {
      this.busy = false;
    }
  }

  /** 超时访客通行码大概率早过期了，走预约 id 直接补记离校 */
  async exitOverdue(item: AccessRecord) {
    const res = await NetworkService.exitByAppointment(item.appointmentId, this.gateName);
    this.getUIContext().showAlertDialog({ message: res.message });
    if (res.ok) {
      await this.loadList();
    }
  }

  /**
   * 调系统扫码界面读访客的二维码，扫出来的就是那 6 位动态码。
   * 扫到只填进输入框，不自动核销——门卫得自己确认这次是进校还是离校。
   * 模拟器没摄像头，这条路径只能在真机上演示；失败也不影响手输。
   */
  async scan() {
    const ctx = this.getUIContext().getHostContext();
    if (!ctx) {
      return;
    }
    const perms: Permissions[] = ['ohos.permission.CAMERA'];
    const auth = await abilityAccessCtrl.createAtManager().requestPermissionsFromUser(ctx, perms);
    if (auth.authResults.length === 0 || auth.authResults[0] !== 0) {
      this.getUIContext().showAlertDialog({ message: '需要相机权限才能扫码，请到系统设置里开启' });
      return;
    }
    try {
      const options: scanBarcode.ScanOptions = {
        scanTypes: [scanCore.ScanType.ALL],
        enableMultiMode: false,
        enableAlbum: true
      };
      const result = await scanBarcode.startScanForResult(ctx, options);
      const scanned = result.originalValue.trim();
      if (!scanned) {
        return;
      }
      this.code = scanned;
      this.resultMsg = '已扫到 ' + scanned + '，请确认进入或离开';
      this.resultOk = false;
    } catch (e) {
      // 门卫自己取消扫码也会抛到这里，不当错误弹窗
      console.error('[SCAN] 扫码未完成: ' + JSON.stringify(e));
    }
  }

  /** 可作为上报关联对象的访客：还在校内或已超时的，都有预约 id 可定位 */
  private linkCandidates(): AccessRecord[] {
    return this.records.filter((r: AccessRecord) =>
      r.status === 'INSIDE' || r.status === 'OVERDUE');
  }

  private linkOptions(): SelectOption[] {
    return this.linkCandidates().map((r: AccessRecord) => {
      const opt: SelectOption = {
        value: (r.visitorName || '预约#' + r.appointmentId)
          + '（受访人 ' + (r.hostName || '-') + '·' + this.statusText(r.status) + '）'
      };
      return opt;
    });
  }

  async submitException() {
    if (!this.exceptionDesc) {
      this.getUIContext().showAlertDialog({ message: '请描述异常情况' });
      return;
    }
    const candidates = this.linkCandidates();
    const apptId = this.linkIndex >= 0 && this.linkIndex < candidates.length
      ? candidates[this.linkIndex].appointmentId : undefined;
    const res = await NetworkService.reportGateException(this.exceptionDesc, this.code, apptId);
    this.getUIContext().showAlertDialog({ message: res.message });
    if (res.ok) {
      this.exceptionDesc = '';
      this.linkIndex = -1;
      this.reporting = false;
    }
  }

  /** 今天（yyyy-MM-dd），本地算即可，记录里的时间前 10 位就是日期 */
  private static today(): string {
    const d = new Date();
    const m = (d.getMonth() + 1).toString().padStart(2, '0');
    const day = d.getDate().toString().padStart(2, '0');
    return `${d.getFullYear()}-${m}-${day}`;
  }

  /** 今日进校人数：enterTime 是今天的记录 */
  private todayEnterCount(): number {
    const t = GateRecords.today();
    return this.records.filter((r: AccessRecord) => (r.enterTime || '').substring(0, 10) === t).length;
  }

  /** 今日离校人数：exitTime 是今天的记录 */
  private todayExitCount(): number {
    const t = GateRecords.today();
    return this.records.filter((r: AccessRecord) => (r.exitTime || '').substring(0, 10) === t).length;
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
      // 页内导航：核销 / 记录
      Row() {
        this.NavBtn('核销', 0)
        this.NavBtn('记录', 1)
      }
      .width('92%').margin({ top: 12 }).padding(4)
      .backgroundColor('#ECEFF3').borderRadius(14)

      Scroll() {
        Column({ space: 16 }) {
          if (this.tab === 0) {
            // ---------- 核销页：今日概况 + 核销 + 超时处置 + 异常上报 ----------
            Row() {
              MetricCell({ label: '今日进校', value: this.todayEnterCount().toString(), color: '#007DFF' })
              MetricCell({ label: '今日离校', value: this.todayExitCount().toString(), color: '#00B578' })
              MetricCell({ label: '当前校内', value: this.insideCount.toString(), color: '#18181A' })
              MetricCell({ label: '超时未离校', value: this.overdueCount.toString(), color: '#D32F2F' })
            }
            .width('100%').padding({ top: 6, bottom: 6 })
            .backgroundColor(Color.White).borderRadius(16)

            Column({ space: 14 }) {
              Row() {
                Text('通行码核销').fontSize(15).fontWeight(FontWeight.Bold).fontColor('#18181A')
                Blank()
                Text('校内 ' + this.insideCount + ' 人')
                  .fontSize(12).fontColor('#007DFF')
              }
              .width('100%')

              Row({ space: 12 }) {
                SymbolGlyph($r('sys.symbol.key_fill')).fontSize(20).fontColor(['#888888'])
                TextInput({ placeholder: '请输入访客的 6 位通行码', text: this.code })
                  .type(InputType.Number)
                  .maxLength(6)
                  .onChange((v: string) => this.code = v)
                  .layoutWeight(1).backgroundColor(Color.Transparent).padding(0)
                Button('扫码')
                  .fontSize(13).height(34)
                  .backgroundColor('#007DFF').borderRadius(17)
                  .onClick(() => this.scan())
              }
              .width('100%').padding(16).backgroundColor('#F7F7F7').borderRadius(12)

              Row({ space: 8 }) {
                SymbolGlyph(this.resultOk
                  ? $r('sys.symbol.checkmark_circle_fill')
                  : $r('sys.symbol.info_circle'))
                  .fontSize(18)
                  .fontColor([this.resultOk ? '#1B5E20' : '#5E5E66'])
                Text(this.resultMsg).fontSize(14).fontColor(this.resultOk ? '#1B5E20' : '#5E5E66')
              }
              .width('100%').padding(14)
              .backgroundColor(this.resultOk ? '#E8F5E9' : '#F1F3F5')
              .borderRadius(10).justifyContent(FlexAlign.Center)

              Row({ space: 12 }) {
                Button('确认进入')
                  .fontSize(15).height(50).layoutWeight(1)
                  .backgroundColor('#007DFF').borderRadius(24)
                  .enabled(!this.busy)
                  .onClick(() => this.handleAction('ENTRY'))

                Button('确认离开')
                  .fontSize(15).height(50).layoutWeight(1)
                  .backgroundColor('#FF9500').borderRadius(24)
                  .enabled(!this.busy)
                  .onClick(() => this.handleAction('EXIT'))
              }
              .width('100%')
            }
            .width('100%').padding(18).backgroundColor(Color.White).borderRadius(16)
            .alignItems(HorizontalAlign.Start)

            // ---------- 超时未离校：可直接补登记 ----------
            if (this.overdue.length > 0) {
              Column({ space: 10 }) {
                Text('超时未离校 (' + this.overdue.length + ')')
                  .fontSize(15).fontWeight(FontWeight.Bold).fontColor('#D32F2F').width('100%')
                ForEach(this.overdue, (item: AccessRecord) => {
                  Row({ space: 10 }) {
                    Column({ space: 4 }) {
                      Text(item.visitorName || ('预约 #' + item.appointmentId))
                        .fontSize(14).fontWeight(FontWeight.Medium).fontColor('#18181A')
                      Text('进校 ' + (item.enterTime || '-').replace('T', ' ').substring(0, 16)
                        + '　受访人 ' + (item.hostName || '-'))
                        .fontSize(12).fontColor('#8E8E93')
                    }
                    .layoutWeight(1).alignItems(HorizontalAlign.Start)

                    Button('登记离校')
                      .fontSize(12).height(32)
                      .backgroundColor('#FFEBEE').fontColor('#D32F2F')
                      .onClick(() => this.exitOverdue(item))
                  }
                  .width('100%')
                }, (item: AccessRecord) => item.id.toString() + item.status)
              }
              .width('100%').padding(16).backgroundColor(Color.White).borderRadius(16)
              .alignItems(HorizontalAlign.Start)
            }

            // ---------- 异常上报 ----------
            if (this.reporting) {
              Column({ space: 12 }) {
                Text('上报异常').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
                TextInput({ placeholder: '例如：有人尾随进校 / 通行码扫不出来', text: this.exceptionDesc })
                  .onChange((v: string) => this.exceptionDesc = v)
                  .backgroundColor('#F7F7F7')
                // 关联访客：选了人，管理员处理时才能直接拉黑/警告
                Select(this.linkOptions())
                  .value(this.linkIndex >= 0 && this.linkIndex < this.linkCandidates().length
                    ? '已关联：' + (this.linkCandidates()[this.linkIndex].visitorName || '-')
                    : '关联访客（可选，不选则只能「仅处理」）')
                  .layoutWeight(1)
                  .enabled(this.linkOptions().length > 0)
                  .onSelect((index: number) => this.linkIndex = index)
                Text(this.code
                  ? '已带上通行码 ' + this.code + '，会自动关联这条预约'
                  : '选了关联访客就按预约上报；通行码输入框里还留着码的话，也会自动关联')
                  .fontSize(12).fontColor('#8E8E93').width('100%')
                Row({ space: 12 }) {
                  Button('提交').fontSize(14).height(40).layoutWeight(1)
                    .onClick(() => this.submitException())
                  Button('取消').fontSize(14).height(40).layoutWeight(1)
                    .backgroundColor('#F1F3F5').fontColor('#5E5E66')
                    .onClick(() => {
                      this.reporting = false;
                      this.linkIndex = -1;
                    })
                }
                .width('100%')
              }
              .width('100%').padding(18).backgroundColor(Color.White).borderRadius(16)
              .alignItems(HorizontalAlign.Start)
            } else {
              Button('上报异常')
                .width('100%').height(44).fontSize(14)
                .backgroundColor('#FFEBEE').fontColor('#D32F2F').borderRadius(22)
                .onClick(() => this.reporting = true)
            }
          } else {
            // ---------- 记录页：筛选 + 历史列表（只读） ----------
            Text((this.keyword || this.dateFrom || this.dateTo ? '筛选结果 (' : '全部记录 (')
              + this.filtered().length + ')')
              .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18181A')
              .width('100%')

            SearchBar({
              keyword: this.keyword,
              dateFrom: this.dateFrom,
              dateTo: this.dateTo,
              placeholder: '搜索访客 / 受访人 / 区域 / 门岗',
              matched: this.filtered().length,
              onKeyword: (v: string) => this.keyword = v,
              onDateFrom: (v: string) => this.dateFrom = v,
              onDateTo: (v: string) => this.dateTo = v
            })

            if (this.filtered().length === 0) {
              Column({ space: 12 }) {
                SymbolGlyph($r('sys.symbol.doc_text')).fontSize(50).fontColor(['#D1D1D6'])
                Text(this.keyword || this.dateFrom || this.dateTo
                  ? '没有匹配的进出记录' : '暂无进出记录').fontColor('#8E8E93')
              }
              .width('100%').padding(40)
            } else {
              ForEach(this.filtered().slice(0, this.limit), (item: AccessRecord) => {
                Column({ space: 6 }) {
                  Row() {
                    Text(item.visitorName || ('预约 #' + item.appointmentId))
                      .fontSize(15).fontWeight(FontWeight.Bold).fontColor('#18181A')
                    Text(this.statusText(item.status))
                      .fontSize(12).fontColor(this.statusColor(item.status))
                  }
                  .width('100%').justifyContent(FlexAlign.SpaceBetween)

                  Text('受访人：' + (item.hostName || '-') + '　区域：' + (item.areaName || '-'))
                    .fontSize(13).fontColor('#5E5E66').width('100%')
                  Text('预约时段：' + (item.visitDate || '-') + ' ' + (item.visitTimeStart || '-')
                    + ' - ' + (item.visitTimeEnd || '-'))
                    .fontSize(12).fontColor('#8E8E93').width('100%')
                  Text('进校时间：' + this.fmt(item.enterTime))
                    .fontSize(14).fontWeight(FontWeight.Medium).fontColor('#18181A').width('100%')
                  Text('离校时间：' + this.fmt(item.exitTime))
                    .fontSize(14).fontWeight(FontWeight.Medium).fontColor('#18181A').width('100%')
                  Text('门岗：' + (item.gateName || '-') + '　操作员：' + (item.operatorName || '-'))
                    .fontSize(12).fontColor('#8E8E93').width('100%')

                  Text('查看预约详情 ›')
                    .fontSize(13).fontColor('#007DFF').width('100%').textAlign(TextAlign.End)
                    .onClick(() => this.openDetail(item.appointmentId))
                }
                .width('100%').padding(14).backgroundColor(Color.White).borderRadius(14)
                .alignItems(HorizontalAlign.Start)
              }, (item: AccessRecord) => item.id.toString() + item.status + (item.exitTime || ''))

              if (this.filtered().length > this.limit) {
                Button('加载更多（还有 ' + (this.filtered().length - this.limit) + ' 条）')
                  .width('100%').height(44).fontSize(14)
                  .backgroundColor(Color.White).fontColor('#007DFF')
                  .onClick(() => this.limit += 20)
              }
            }
          }
        }
        .width('92%').padding({ top: 16, bottom: 40 })
      }
      .width('100%').layoutWeight(1).align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }
}
