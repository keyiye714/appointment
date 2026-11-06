/**
 * 行程状态跟踪：把预约的一生画成一条进度线。
 * 提交申请 → 受访人确认 → 管理员审批 → 到校通行 → 离校完成，
 * 中间任何一个环节被拒，线就停在那一格并变红。
 */
@Component
export struct StatusTracker {
  @Prop status: string = '';

  private static readonly LABELS: string[] = ['提交', '确认', '审批', '通行', '离校'];

  /** 当前停在第几步（0 = 刚提交）。5 表示 5 步全走完 */
  private stage(): number {
    if (this.status === 'PENDING_HOST') return 1;
    if (this.status === 'PENDING_ADMIN') return 2;
    if (this.status === 'APPROVED') return 3;
    if (this.status === 'INSIDE') return 4;
    if (this.status === 'FINISHED') return 5;
    // 卡住的分支：停在出事的那一步
    if (this.status === 'REJECTED_HOST') return 1;
    if (this.status === 'REJECTED_ADMIN') return 2;
    if (this.status === 'NO_SHOW') return 3;
    if (this.status === 'OVERDUE') return 4;
    return 0; // CANCELLED / EXPIRED
  }

  private failed(): boolean {
    return this.status === 'REJECTED_HOST' || this.status === 'REJECTED_ADMIN'
      || this.status === 'NO_SHOW' || this.status === 'OVERDUE';
  }

  private killed(): boolean {
    return this.status === 'CANCELLED' || this.status === 'EXPIRED';
  }

  private dotColor(i: number): string {
    if (this.status === 'FINISHED') return '#00B578';
    const s = this.stage();
    if (this.killed()) return '#D8DBE0';
    if (i < s) return '#007DFF';
    if (i === s) return this.failed() ? '#FF3B30' : '#007DFF';
    return '#E3E6EA';
  }

  private lineColor(i: number): string {
    if (this.status === 'FINISHED') return '#00B578';
    if (this.killed()) return '#E3E6EA';
    return i < this.stage() ? '#007DFF' : '#E3E6EA';
  }

  private labelColor(i: number): string {
    if (this.killed()) return '#C7C7CC';
    if (this.status === 'FINISHED') return '#00B578';
    return i <= this.stage() ? '#3A3A3C' : '#C7C7CC';
  }

  build() {
    Column({ space: 6 }) {
      Row() {
        ForEach(StatusTracker.LABELS, (label: string, i: number) => {
          Column({ space: 4 }) {
            Circle({ width: i <= this.stage() || this.status === 'FINISHED' ? 9 : 7, height: i <= this.stage() || this.status === 'FINISHED' ? 9 : 7 })
              .fill(this.dotColor(i))
            Text(label).fontSize(9).fontColor(this.labelColor(i))
          }
          .width(40)

          if (i < StatusTracker.LABELS.length - 1) {
            Column()
              .height(2).layoutWeight(1).backgroundColor(this.lineColor(i))
              .margin({ bottom: 14 })
          }
        }, (label: string) => label)
      }
      .width('100%')

      Text(this.summary())
        .fontSize(11).fontColor(this.killed() ? '#C7C7CC' : '#8E8E93')
        .width('100%')
    }
    .width('100%').padding({ top: 10, bottom: 10, left: 12, right: 12 })
    .backgroundColor('#FAFBFC').borderRadius(12)
    .alignItems(HorizontalAlign.Start)
  }

  /** 一句话说明现在卡在哪 / 下一步是什么 */
  private summary(): string {
    if (this.status === 'PENDING_HOST') return '等待受访人确认';
    if (this.status === 'PENDING_ADMIN') return '受访人已确认，等待管理员终审';
    if (this.status === 'APPROVED') return '已批准，来访当天出示通行码进校';
    if (this.status === 'INSIDE') return '访客已进校，离校核销后完成';
    if (this.status === 'FINISHED') return '本次来访已完成';
    if (this.status === 'REJECTED_HOST') return '受访人拒绝了这次来访，流程终止';
    if (this.status === 'REJECTED_ADMIN') return '管理员未通过，流程终止';
    if (this.status === 'CANCELLED') return '预约已取消';
    if (this.status === 'EXPIRED') return '预约超时作废';
    if (this.status === 'NO_SHOW') return '来访当天没有到校';
    if (this.status === 'OVERDUE') return '超过 18:00 仍未离校，已上报异常';
    return '';
  }
}
