import { router } from '@kit.ArkUI';
import { NetworkService, AccessRecord } from '../utils/NetworkService';

/**
 * 全校访客进出记录，管理员和门卫都能看。
 * 数据就是 access_records 表，一次进校 + 一次离校合成一条，不再像原来那样进出各记一行日志。
 */
@Entry
@Component
struct LogPage {
  @State records: AccessRecord[] = [];
  @State insideCount: number = 0;
  @State overdueCount: number = 0;

  aboutToAppear() {
    this.loadData();
  }

  onPageShow() {
    this.loadData();
  }

  async loadData() {
    const ov = await NetworkService.getGateOverview();
    if (ov.ok && ov.data) {
      this.insideCount = ov.data.insideCount;
      this.overdueCount = ov.data.overdueCount;
    }
    const res = await NetworkService.getGateRecords();
    this.records = res.ok && res.data ? res.data : [];
  }

  fmt(t: string): string {
    if (!t) {
      return '-';
    }
    return t.replace('T', ' ').substring(0, 16);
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

  build() {
    Column() {
      Row() {
        Text('访客进出记录').fontSize(24).fontWeight(FontWeight.Bold).fontColor('#18181A')
        Text('校内 ' + this.insideCount + ' 人　超时 ' + this.overdueCount + ' 人')
          .fontSize(13).fontColor('#8E8E93')
      }
      .width('92%').justifyContent(FlexAlign.SpaceBetween)
      .margin({ top: 40, bottom: 16 })

      if (this.records.length === 0) {
        Column({ space: 16 }) {
          SymbolGlyph($r('sys.symbol.doc_text')).fontSize(60).fontColor(['#D1D1D6'])
          Text('暂无进出记录').fontSize(16).fontColor('#8E8E93')
        }
        .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else {
        List({ space: 14 }) {
          ForEach(this.records, (item: AccessRecord) => {
            ListItem() {
              Column({ space: 8 }) {
                Row() {
                  Text('预约 #' + item.appointmentId)
                    .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18181A')
                  Text(this.statusText(item.status))
                    .fontSize(12)
                    .padding({ left: 10, right: 10, top: 3, bottom: 3 })
                    .borderRadius(12).backgroundColor('#F1F3F5')
                    .fontColor(this.statusColor(item.status))
                }
                .width('100%').justifyContent(FlexAlign.SpaceBetween)

                Row({ space: 6 }) {
                  SymbolGlyph($r('sys.symbol.arrow_right_circle')).fontSize(14).fontColor(['#1B5E20'])
                  Text('进校 ' + this.fmt(item.enterTime)).fontSize(13).fontColor('#5E5E66')
                }
                .width('100%')

                Row({ space: 6 }) {
                  SymbolGlyph($r('sys.symbol.arrow_left_circle')).fontSize(14).fontColor(['#B71C1C'])
                  Text('离校 ' + this.fmt(item.exitTime)).fontSize(13).fontColor('#5E5E66')
                }
                .width('100%')

                Text('门岗：' + (item.gateName || '-') + '　操作员：' + (item.operatorName || '-'))
                  .fontSize(12).fontColor('#8E8E93').width('100%')
              }
              .width('100%').padding(16).backgroundColor(Color.White).borderRadius(16)
              .alignItems(HorizontalAlign.Start)
              .shadow({ radius: 8, color: '#05000000', offsetX: 0, offsetY: 2 })
            }
          })
        }
        .width('92%').layoutWeight(1).scrollBar(BarState.Off).padding({ bottom: 10 })
      }

      Button('返回')
        .width('92%').height(48).fontSize(16)
        .backgroundColor('#F1F3F5').fontColor('#5E5E66').borderRadius(24)
        .margin({ top: 10, bottom: 20 })
        .onClick(() => router.back())
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }
}
