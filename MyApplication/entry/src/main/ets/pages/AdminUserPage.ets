import { NetworkService, UserItem } from '../utils/NetworkService';
import { PageHeader } from './PageHeader';

/**
 * 用户账号管理。管理员工作台点「账号管理」进来。
 * 门卫和管理员有核销、全量权限，不能自助注册，只能从这里开；
 * 封禁后后端会立刻吊销已签发的 token，不是等 token 自己过期。
 */
@Entry
@Component
struct AdminUserPage {
  @State users: UserItem[] = [];
  @State loading: boolean = true;
  /** 空串 = 全部角色 */
  @State roleFilter: string = '';

  @State creating: boolean = false;
  @State newUsername: string = '';
  @State newPassword: string = '';
  @State newRole: string = 'GUARD';
  @State newRealName: string = '';
  @State newPhone: string = '';
  @State saving: boolean = false;

  /** 正在给谁重置密码，空串表示没在重置 */
  @State resetFor: string = '';
  @State resetPwd: string = '';

  private filters: string[] = ['全部', 'GUARD', 'ADMIN', 'HOST', 'VISITOR'];

  async aboutToAppear() {
    await this.load();
  }

  async load() {
    const res = await NetworkService.getUsers(this.roleFilter);
    this.users = res.ok && res.data ? res.data : [];
    this.loading = false;
  }

  async switchFilter(label: string) {
    this.roleFilter = label === '全部' ? '' : label;
    await this.load();
  }

  async submit() {
    if (!this.newUsername || !this.newPassword) {
      this.getUIContext().showAlertDialog({ message: '用户名和密码不能为空' });
      return;
    }
    this.saving = true;
    try {
      const res = await NetworkService.createUser(this.newUsername.trim(), this.newPassword,
        this.newRole, this.newRealName.trim(), this.newPhone.trim());
      if (res.ok) {
        this.newUsername = '';
        this.newPassword = '';
        this.newRealName = '';
        this.newPhone = '';
        this.creating = false;
      }
      this.getUIContext().showAlertDialog({ message: res.message });
      await this.load();
    } finally {
      this.saving = false;
    }
  }

  async doToggle(item: UserItem) {
    const res = await NetworkService.toggleUser(item.username);
    this.getUIContext().showAlertDialog({ message: res.message });
    await this.load();
  }

  async doReset() {
    if (this.resetPwd.length < 6) {
      this.getUIContext().showAlertDialog({ message: '新密码至少 6 位' });
      return;
    }
    const res = await NetworkService.resetPassword(this.resetFor, this.resetPwd);
    this.getUIContext().showAlertDialog({ message: res.message });
    if (res.ok) {
      this.resetFor = '';
      this.resetPwd = '';
    }
  }

  toggle(item: UserItem) {
    const disabled = item.status === 'DISABLED';
    this.getUIContext().showAlertDialog({
      title: disabled ? '解封账号' : '封禁账号',
      message: disabled
        ? '解封后 ' + item.username + ' 可以重新登录。'
        : '封禁后 ' + item.username + ' 会被立刻踢下线，已登录的会话全部失效。',
      primaryButton: {
        value: '取消',
        action: () => {}
      },
      secondaryButton: {
        value: disabled ? '确定解封' : '确定封禁',
        fontColor: disabled ? '#007DFF' : '#D32F2F',
        action: () => this.doToggle(item)
      }
    });
  }

  roleText(role: string): string {
    if (role === 'ADMIN') return '管理员';
    if (role === 'GUARD') return '门卫';
    if (role === 'HOST') return '受访人';
    if (role === 'VISITOR') return '访客';
    return role || '未知';
  }

  roleColor(role: string): string {
    if (role === 'ADMIN') return '#D32F2F';
    if (role === 'GUARD') return '#007DFF';
    if (role === 'HOST') return '#00B578';
    return '#FF9500';
  }

  build() {
    Column() {
      PageHeader({ title: '账号管理' })

      Scroll() {
        Column({ space: 16 }) {
          // ---------- 角色筛选 ----------
          Row({ space: 8 }) {
            ForEach(this.filters, (f: string) => {
              Text(f === '全部' ? '全部' : this.roleText(f))
                .fontSize(13)
                .padding({ left: 14, right: 14, top: 7, bottom: 7 })
                .borderRadius(16)
                .backgroundColor((f === '全部' && !this.roleFilter) || f === this.roleFilter ? '#007DFF' : Color.White)
                .fontColor((f === '全部' && !this.roleFilter) || f === this.roleFilter ? Color.White : '#5E5E66')
                .onClick(() => this.switchFilter(f))
            }, (f: string) => f)
          }
          .width('100%')

          // ---------- 新建账号 ----------
          if (this.creating) {
            Column({ space: 12 }) {
              Text('新建后台账号').fontSize(15).fontWeight(FontWeight.Bold).width('100%')
              Text('只能建门卫或管理员。访客和受访人走注册页自助注册。')
                .fontSize(12).fontColor('#8E8E93').width('100%')

              TextInput({ placeholder: '登录用户名', text: this.newUsername })
                .onChange((v: string) => this.newUsername = v)
                .backgroundColor('#F7F7F7').borderRadius(12)

              TextInput({ placeholder: '初始密码', text: this.newPassword })
                .type(InputType.Password)
                .onChange((v: string) => this.newPassword = v)
                .backgroundColor('#F7F7F7').borderRadius(12)

              TextInput({ placeholder: '真实姓名（门卫用，会作为门岗名显示）', text: this.newRealName })
                .onChange((v: string) => this.newRealName = v)
                .backgroundColor('#F7F7F7').borderRadius(12)

              TextInput({ placeholder: '手机号（选填）', text: this.newPhone })
                .type(InputType.PhoneNumber)
                .onChange((v: string) => this.newPhone = v)
                .backgroundColor('#F7F7F7').borderRadius(12)

              Row({ space: 12 }) {
                ForEach(['GUARD', 'ADMIN'], (r: string) => {
                  Text(this.roleText(r))
                    .fontSize(13)
                    .padding({ left: 16, right: 16, top: 8, bottom: 8 })
                    .borderRadius(16)
                    .backgroundColor(this.newRole === r ? '#007DFF' : '#F1F3F5')
                    .fontColor(this.newRole === r ? Color.White : '#5E5E66')
                    .onClick(() => this.newRole = r)
                }, (r: string) => r)
              }
              .width('100%')

              Row({ space: 12 }) {
                Button(this.saving ? '创建中...' : '确认创建')
                  .fontSize(14).height(42).layoutWeight(1)
                  .enabled(!this.saving)
                  .onClick(() => this.submit())
                Button('取消').fontSize(14).height(42).layoutWeight(1)
                  .backgroundColor('#F1F3F5').fontColor('#5E5E66')
                  .onClick(() => this.creating = false)
              }
              .width('100%')
            }
            .width('100%').padding(18).backgroundColor(Color.White).borderRadius(20)
            .alignItems(HorizontalAlign.Start)
          } else {
            Button('+ 新建门卫 / 管理员账号')
              .width('100%').height(48).fontSize(15)
              .backgroundColor('#E8F1FF').fontColor('#007DFF').borderRadius(24)
              .onClick(() => this.creating = true)
          }

          // ---------- 列表 ----------
          Text('账号 (' + this.users.length + ')')
            .fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18181A').width('100%')

          if (this.loading) {
            Text('加载中...').fontSize(14).fontColor('#8E8E93').padding(30)
          } else if (this.users.length === 0) {
            Column({ space: 12 }) {
              SymbolGlyph($r('sys.symbol.person')).fontSize(50).fontColor(['#D1D1D6'])
              Text('该角色下还没有账号').fontColor('#8E8E93')
            }
            .width('100%').padding(40)
          } else {
            ForEach(this.users, (item: UserItem) => {
              Column({ space: 8 }) {
                Row({ space: 10 }) {
                  Text(item.username).fontSize(16).fontWeight(FontWeight.Bold).fontColor('#18181A')
                  Text(this.roleText(item.role))
                    .fontSize(11).fontColor(this.roleColor(item.role))
                    .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                    .borderRadius(10).backgroundColor('#F1F3F5')
                  if (item.status === 'DISABLED') {
                    Text('已封禁')
                      .fontSize(11).fontColor('#D32F2F')
                      .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                      .borderRadius(10).backgroundColor('#FFEBEE')
                  }
                }
                .width('100%')

                Text('姓名：' + (item.realName ? item.realName : '未填写')
                  + '　手机号：' + (item.phone ? item.phone : '未填写'))
                  .fontSize(13).fontColor('#5E5E66').width('100%')

                if (item.building) {
                  Text('住处：' + item.building + ' ' + (item.roomNumber ? item.roomNumber : ''))
                    .fontSize(13).fontColor('#5E5E66').width('100%')
                }

                Divider().color('#F1F3F5')

                if (this.resetFor === item.username) {
                  TextInput({ placeholder: '新密码（至少 6 位）', text: this.resetPwd })
                    .type(InputType.Password)
                    .onChange((v: string) => this.resetPwd = v)
                    .backgroundColor('#F7F7F7')
                  Text('重置后该账号已登录的会话会失效，需要重新登录。')
                    .fontSize(12).fontColor('#8E8E93').width('100%')
                  Row({ space: 12 }) {
                    Button('确认重置').fontSize(13).height(36).layoutWeight(1)
                      .backgroundColor('#FFEBEE').fontColor('#D32F2F')
                      .onClick(() => this.doReset())
                    Button('取消').fontSize(13).height(36).layoutWeight(1)
                      .backgroundColor('#F1F3F5').fontColor('#5E5E66')
                      .onClick(() => { this.resetFor = ''; this.resetPwd = ''; })
                  }
                  .width('100%')
                } else {
                  Row({ space: 12 }) {
                    Button('重置密码')
                      .fontSize(13).height(36).layoutWeight(1)
                      .backgroundColor('#E8F1FF').fontColor('#007DFF')
                      .onClick(() => { this.resetFor = item.username; this.resetPwd = ''; })
                    Button(item.status === 'DISABLED' ? '解封账号' : '封禁账号')
                      .fontSize(13).height(36).layoutWeight(1)
                      .backgroundColor(item.status === 'DISABLED' ? '#F1F3F5' : '#FFEBEE')
                      .fontColor(item.status === 'DISABLED' ? '#007DFF' : '#D32F2F')
                      .onClick(() => this.toggle(item))
                  }
                  .width('100%')
                }
              }
              .width('100%').padding(16).backgroundColor(Color.White).borderRadius(16)
              .alignItems(HorizontalAlign.Start)
              .shadow({ radius: 6, color: '#0A000000', offsetX: 0, offsetY: 2 })
            }, (item: UserItem) => item.username + (item.status || ''))
          }
        }
        .width('92%').padding({ top: 16, bottom: 40 })
      }
      .width('100%').layoutWeight(1).align(Alignment.Top)
    }
    .width('100%').height('100%').backgroundColor('#F7F9FA')
  }
}
