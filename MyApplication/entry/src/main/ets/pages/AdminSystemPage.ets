import { router } from '@kit.ArkUI';
import { NetworkService } from '../utils/NetworkService';
import { PageHeader } from './PageHeader';

/**
 * 系统工具。管理员工作台点「系统工具」进来。
 * 这里放演示用的手动触发——正式环境靠定时任务，答辩时不用真等到傍晚。
 */
@Entry
@Component
struct AdminSystemPage {
  @State running: boolean = false;

  async run(task: string) {
    this.running = true;
    try {
      const res = await NetworkService.runSchedule(task);
      this.getUIContext().showAlertDialog({ message: res.message });
    } finally {
      this.running = false;
    }
  }

  build() {
    Column() {
      PageHeader({ title: '系统工具' })

      Scroll() {
        Column({ space: 16 }) {
          Column({ space: 12 }) {
            Text('离校管控').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
            Text('正式环境由定时任务自动执行：每天 17:30 提醒访客离校，18:00 闭校后把仍未离校的记成超时并生成工单。答辩演示时不用等到傍晚，点下面手动触发。')
              .fontSize(13).fontColor('#8E8E93').width('100%')

            Button(this.running ? '执行中...' : '立即执行 17:30 离校提醒')
              .width('100%').height(46).fontSize(14)
              .backgroundColor('#FFF4E5').fontColor('#FF9500').borderRadius(23)
              .enabled(!this.running)
              .onClick(() => this.run('remind'))

            Button(this.running ? '执行中...' : '立即执行 18:00 超时判定')
              .width('100%').height(46).fontSize(14)
              .backgroundColor('#FFEBEE').fontColor('#D32F2F').borderRadius(23)
              .enabled(!this.running)
              .onClick(() => this.run('overdue'))
          }
          .width('100%').padding(18).backgroundColor(Color.White).borderRadius(16)
          .alignItems(HorizontalAlign.Start)

          Column({ space: 12 }) {
            Text('预约单异常分支').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
            Text('每小时自动扫一遍：受访人 24 小时没确认就催办，距来访不足 2 小时还没确认就作废，'
              + '时段过了还没进校就记未到访。这三条规格里写明了，正式环境不用人管。')
              .fontSize(13).fontColor('#8E8E93').width('100%')

            Button(this.running ? '执行中...' : '催办超 24 小时未确认的申请')
              .width('100%').height(46).fontSize(14)
              .backgroundColor('#FFF4E5').fontColor('#FF9500').borderRadius(23)
              .enabled(!this.running)
              .onClick(() => this.run('urge'))

            Button(this.running ? '执行中...' : '作废来访前 2 小时仍未确认的申请')
              .width('100%').height(46).fontSize(14)
              .backgroundColor('#FFEBEE').fontColor('#D32F2F').borderRadius(23)
              .enabled(!this.running)
              .onClick(() => this.run('expire'))

            Button(this.running ? '执行中...' : '标记时段已过仍未进校的预约')
              .width('100%').height(46).fontSize(14)
              .backgroundColor('#F1F3F5').fontColor('#5E5E66').borderRadius(23)
              .enabled(!this.running)
              .onClick(() => this.run('noshow'))
          }
          .width('100%').padding(18).backgroundColor(Color.White).borderRadius(16)
          .alignItems(HorizontalAlign.Start)

          Column({ space: 12 }) {
            Text('其它').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
            Button('查看访客进出记录')
              .width('100%').height(46).fontSize(15)
              .backgroundColor(Color.Transparent).fontColor('#007DFF')
              .border({ width: 1, color: '#007DFF' }).borderRadius(23)
              .onClick(() => router.pushUrl({ url: 'pages/LogPage' }))
            Button('查看操作日志')
              .width('100%').height(46).fontSize(15)
              .backgroundColor(Color.Transparent).fontColor('#007DFF')
              .border({ width: 1, color: '#007DFF' }).borderRadius(23)
              .onClick(() => router.pushUrl({ url: 'pages/AdminLogPage' }))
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
