import { scanBarcode, scanCore } from '@kit.ScanKit';
import { abilityAccessCtrl, Permissions } from '@kit.AbilityKit';
import { NetworkService, GateOverview, NameCount, AccessRecord } from '../utils/NetworkService';
import { StatCard } from './StatCard';
import { MetricCell } from './MetricCell';

/**
 * 门岗核销首页。作为 MainPage 的「首页」页签嵌入，顶栏与退出登录由外壳统一提供。
 * 访客出示动态码：可以扫码，也可以手输那 6 位数字（模拟器没摄像头，扫码只能真机演示）。
 * 门岗名直接用登录账号的真实姓名（东门岗 / 西门岗），不为两个门卫单独建表。
 */
@Component
export struct GatePage {
  /**
   * MainPage 切页签、从子页面返回时 +1。
   * @Component 上的 onPageShow 不生效（只有 @Entry 页面才有），
   * 所以门卫核销完切去「进出记录」再切回来，校内人数得靠这个刷新。
   */
  @Prop @Watch('onTick') tick: number = 0;

  @State code: string = '';
  @State gateName: string = '';
  @State resultMsg: string = '请确认通行码后操作';
  @State resultOk: boolean = false;
  @State busy: boolean = false;

  @State insideCount: number = 0;
  @State overdueCount: number = 0;
  @State todayEnter: number = 0;
  @State todayExit: number = 0;
  @State totalRecords: number = 0;
  @State byArea: NameCount[] = [];
  /** 超时未离校的访客，可以直接在这里补登记离校 */
  @State overdue: AccessRecord[] = [];

  /** 异常上报输入区是否展开 */
  @State reporting: boolean = false;
  @State exceptionDesc: string = '';

  async aboutToAppear() {
    this.gateName = AppStorage.get<string>('realName') || '门岗';
    await this.loadData();
  }

  onTick() {
    this.loadData();
  }

  async loadData() {
    const ov = await NetworkService.getGateOverview();
    if (ov.ok && ov.data) {
      this.insideCount = ov.data.insideCount;
      this.overdueCount = ov.data.overdueCount;
      this.todayEnter = ov.data.todayEnter;
      this.todayExit = ov.data.todayExit;
      this.totalRecords = ov.data.totalRecords;
      this.byArea = ov.data.byArea ? ov.data.byArea : [];
      this.overdue = ov.data.overdue ? ov.data.overdue : [];
    }
  }

  /** 超时访客通行码大概率早过期了，走预约 id 直接补记离校 */
  async exitOverdue(item: AccessRecord) {
    const res = await NetworkService.exitByAppointment(item.appointmentId, this.gateName);
    this.getUIContext().showAlertDialog({ message: res.message });
    if (res.ok) {
      await this.loadData();
    }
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
      const msg = res.message;
      this.resultMsg = msg;
      this.resultOk = res.ok;
      this.getUIContext().showAlertDialog({ message: msg });
      if (res.ok) {
        this.code = '';
        await this.loadData();
      }
    } finally {
      this.busy = false;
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

    // 已经授过权就直接返回，不会重复弹窗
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

  async submitException() {
    if (!this.exceptionDesc) {
      this.getUIContext().showAlertDialog({ message: '请描述异常情况' });
      return;
    }
    const res = await NetworkService.reportGateException(this.exceptionDesc);
    this.getUIContext().showAlertDialog({ message: res.ok ? '已上报，等待管理员处理' : res.message });
    if (res.ok) {
      this.exceptionDesc = '';
      this.reporting = false;
    }
  }

  build() {
    Column() {
      Scroll() {
        Column({ space: 16 }) {
          // ---------- 核销 ----------
          Column({ space: 16 }) {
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
          .width('100%').padding(20).backgroundColor(Color.White).borderRadius(20)
          .shadow({ radius: 10, color: '#0A000000', offsetX: 0, offsetY: 4 })

          // ---------- 概览 ----------
          Row({ space: 12 }) {
            StatCard({ label: '校内人数', value: this.insideCount.toString(), color: '#007DFF' })
            StatCard({ label: '超时未离校', value: this.overdueCount.toString(), color: '#D32F2F' })
          }
          .width('100%')

          // ---------- 今日流量 ----------
          Column({ space: 12 }) {
            Text('今日流量').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
            Row() {
              MetricCell({ label: '今日进校', value: this.todayEnter.toString(), color: '#007DFF', pad: 0 })
              MetricCell({ label: '今日离校', value: this.todayExit.toString(), color: '#FF9500', pad: 0 })
              MetricCell({ label: '累计登记', value: this.totalRecords.toString(), color: '#18181A', pad: 0 })
            }
            .width('100%')

            if (this.overdueCount > 0) {
              Row({ space: 8 }) {
                SymbolGlyph($r('sys.symbol.exclamationmark_triangle_fill'))
                  .fontSize(16).fontColor(['#D32F2F'])
                Text('有 ' + this.overdueCount + ' 位访客超过闭校时间仍未离校，请联系受访人协助')
                  .fontSize(12).fontColor('#D32F2F').layoutWeight(1)
              }
              .width('100%').padding(10).backgroundColor('#FFEBEE').borderRadius(10)
            }
          }
          .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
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
            .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
            .alignItems(HorizontalAlign.Start)
          }

          // ---------- 校内访客分布在哪些区域 ----------
          Column({ space: 12 }) {
            Text('校内访客分布').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
            if (this.byArea.length === 0) {
              Text('当前校内没有访客').fontSize(13).fontColor('#8E8E93')
                .width('100%').padding(12).textAlign(TextAlign.Center)
            } else {
              ForEach(this.byArea, (a: NameCount) => {
                Row({ space: 10 }) {
                  Text(a.name).fontSize(13).fontColor('#5E5E66').width(90)
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Column() {
                    Row()
                      .height(14)
                      .width(Math.max(8, a.count * 100 / this.insideCount) + '%')
                      .backgroundColor('#007DFF').borderRadius(7)
                  }
                  .layoutWeight(1).alignItems(HorizontalAlign.Start)
                  Text(a.count + ' 人').fontSize(13).fontColor('#18181A').width(44)
                    .textAlign(TextAlign.End)
                }
                .width('100%')
              }, (a: NameCount) => a.name + a.count)
            }
          }
          .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
          .alignItems(HorizontalAlign.Start)

          // ---------- 异常上报 ----------
          if (this.reporting) {
            Column({ space: 12 }) {
              Text('上报异常').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
              TextInput({ placeholder: '例如：有人尾随进校 / 通行码扫不出来', text: this.exceptionDesc })
                .onChange((v: string) => this.exceptionDesc = v)
                .backgroundColor('#F7F7F7')
              Row({ space: 12 }) {
                Button('提交').fontSize(14).height(40).layoutWeight(1)
                  .onClick(() => this.submitException())
                Button('取消').fontSize(14).height(40).layoutWeight(1)
                  .backgroundColor('#F1F3F5').fontColor('#5E5E66')
                  .onClick(() => this.reporting = false)
              }
              .width('100%')
            }
            .width('100%').padding(20).backgroundColor(Color.White).borderRadius(20)
            .alignItems(HorizontalAlign.Start)
          } else {
            Button('上报异常')
              .width('100%').height(46).fontSize(15)
              .backgroundColor('#FFEBEE').fontColor('#D32F2F').borderRadius(23)
              .onClick(() => this.reporting = true)
          }
        }
        .width('92%').padding({ top: 16, bottom: 40 })
      }
      .width('100%').layoutWeight(1).align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }
}
