import http from '@ohos.net.http';
import util from '@ohos.util';
import { Appointment } from '../models/Appointment';

/** 统一返回结构。原来失败只返回 null，页面拿不到后端给的具体原因 */
export interface BookingRules {
  closedWeekdays: string;
  closedDates: string;
  updatedBy?: string;
  updatedAt?: string;
  status?: string;
}

export interface ApiResult<T> {
  ok: boolean;
  message: string;
  data: T | null;
}

export interface Area {
  id: number;
  name: string;
  enabled: boolean;
  sortOrder: number;
}

export interface RosterItem {
  id: number;
  code: string;
  name: string;
  type: string;
  building: string;
  room: string;
  registered: boolean;
  /** 该人员的登录账号名，预约按它投递。未注册时为空字符串 */
  username: string;
}

export interface Credential {
  code: string;
  secondsLeft: number;
}

export interface AccessRecord {
  id: number;
  appointmentId: number;
  enterTime: string;
  exitTime: string;
  status: string;
  gateName: string;
  operatorName: string;
  /** 以下由后端按 appointmentId 关联预约单填充 */
  visitorName?: string;
  visitorPhone?: string;
  hostName?: string;
  areaName?: string;
  visitDate?: string;
  visitTimeStart?: string;
  visitTimeEnd?: string;
  appointmentStatus?: string;
}

export interface ExceptionTicket {
  id: number;
  type: string;
  appointmentId: number;
  reporter: string;
  description: string;
  status: string;
  handler: string;
  handleNote: string;
  createdAt: string;
  handledAt?: string;
}

export interface AppNotification {
  id: number;
  title: string;
  content: string;
  type: string;
  read: boolean;
  createdAt: string;
}

/** 校园公告，管理员发布，首页展示 */
export interface Announcement {
  id: number;
  title: string;
  content: string;
  author: string;
  /** 配图 id，没有配图时为空 */
  imageId?: number;
  createdAt: string;
}

export interface GateOverview {
  insideCount: number;
  overdueCount: number;
  inside: AccessRecord[];
  overdue: AccessRecord[];
  /** 校内访客按访问区域的分布 */
  byArea: NameCount[];
  todayEnter: number;
  todayExit: number;
  totalRecords: number;
}

/** 名字 + 数量。区域分布、门岗概览都用这个形状 */
export interface NameCount {
  name: string;
  count: number;
}

export interface StatusCount {
  status: string;
  count: number;
}

export interface DayCount {
  date: string;
  count: number;
}

export interface VisitorRank {
  name: string;
  phone: string;
  count: number;
}

export interface StatsOverview {
  totalAppointments: number;
  todayAppointments: number;
  weekAppointments: number;
  insideCount: number;
  overdueCount: number;
  pendingHost: number;
  pendingAdmin: number;
  finishedCount: number;
  openTickets: number;
  blacklistCount: number;
  rosterCount: number;
  registeredCount: number;
  areaCount: number;
  userCount: number;
}

export interface AdminStats {
  overview: StatsOverview;
  byStatus: StatusCount[];
  byArea: NameCount[];
  last7days: DayCount[];
  topVisitors: VisitorRank[];
}

export interface BlacklistItem {
  id: number;
  idCard: string;
  phone: string;
  reason: string;
  createdBy: string;
}

export interface BlacklistCheck {
  hit: boolean;
  reason: string;
}

/** 访客自查自己有没有被拉黑：blocked=true 时 reason 是拉黑原因 */
export interface MyBlacklistStatus {
  blocked: boolean;
  reason: string;
}

export interface UserItem {
  id: number;
  username: string;
  role: string;
  realName: string;
  phone: string;
  status: string;
  building: string;
  roomNumber: string;
}

export interface VisitLogItem {
  id: number;
  operation: string;
  appointmentId: number;
  operator: string;
  detail: string;
  logTime: string;
}

export interface ProfileTicket {
  type: string;
  description: string;
  status: string;
  createdAt: string;
}

/** 审批时给管理员看的访客画像 */
export interface VisitorProfile {
  found: boolean;
  visitCount: number;
  finishedCount: number;
  rejectedCount: number;
  noShowCount: number;
  ticketCount: number;
  tickets: ProfileTicket[];
  blacklistHit: boolean;
  blacklistReason: string;
  lastVisitDate: string;
}

export class NetworkService {
  /**
   * 10.0.2.2 是鸿蒙模拟器访问宿主机的固定别名，等价于宿主机的 localhost。
   * 用真机调试时改成电脑的局域网 IP，例如 http://192.168.1.10:8080
   */
  static readonly BASE: string = 'http://10.0.2.2:8080';

  static async request<TResult, TData>(
    path: string,
    method: http.RequestMethod,
    data?: TData,
    readTimeoutMs: number = 5000
  ): Promise<ApiResult<TResult>> {
    const httpRequest = http.createHttp();
    try {
      const headers: Record<string, string> = {
        'Content-Type': 'application/json',
        'Accept': 'application/json'
      };

      // 登录后拿到的 token，所有需要鉴权的接口都靠它
      const token = AppStorage.get<string>('token');
      if (token) {
        headers['Authorization'] = token;
      }

      const options: http.HttpRequestOptions = {
        method: method,
        header: headers,
        connectTimeout: 5000,
        // 消息长轮询要挂 30 秒，默认 5 秒会被自己掐断
        readTimeout: readTimeoutMs
      };

      // DELETE 没有请求体。给 extraData 塞空字符串会被 http 模块判成参数错误
      // （BusinessError 401 Parameter error，请求根本发不出去），所以干脆不设这个字段
      if (data) {
        options.extraData = JSON.stringify(data);
      }

      const response = await httpRequest.request(NetworkService.BASE + path, options);
      const body = response.result as string;

      if (response.responseCode === 200) {
        const parsed = JSON.parse(body) as Record<string, Object>;
        // 后端业务失败也回 200，只在 body 里写 status=fail，所以不能只看状态码
        if (parsed && parsed.status === 'fail') {
          const failMsg = parsed.message as string;
          return { ok: false, message: failMsg || '操作失败', data: null };
        }
        const okMsg = parsed && parsed.message ? parsed.message as string : '';
        return { ok: true, message: okMsg, data: parsed as TResult };
      }
      return { ok: false, message: NetworkService.extractMessage(body), data: null };
    } catch (e) {
      console.error('[NETWORK] 请求异常: ' + JSON.stringify(e));
      return { ok: false, message: '网络连接失败，请检查后端是否已启动', data: null };
    } finally {
      httpRequest.destroy();
    }
  }

  /** 后端报错时可能是 {"status":"fail","message":"..."}，也可能是纯文本 "Error: ..." */
  private static extractMessage(body: string): string {
    if (!body) {
      return '请求失败';
    }
    try {
      const obj = JSON.parse(body) as Record<string, string>;
      if (obj && obj.message) {
        return obj.message;
      }
    } catch (e) {
      // 不是 JSON，按纯文本处理
    }
    return body.startsWith('Error:') ? body.substring(6).trim() : body;
  }

  private static get<T>(path: string): Promise<ApiResult<T>> {
    return NetworkService.request<T, Record<string, string>>(path, http.RequestMethod.GET);
  }

  private static post<T>(path: string, data?: Record<string, string>): Promise<ApiResult<T>> {
    return NetworkService.request<T, Record<string, string>>(path, http.RequestMethod.POST, data);
  }

  private static put<T>(path: string, data?: Record<string, string>): Promise<ApiResult<T>> {
    return NetworkService.request<T, Record<string, string>>(path, http.RequestMethod.PUT, data);
  }

  private static del<T>(path: string): Promise<ApiResult<T>> {
    return NetworkService.request<T, Record<string, string>>(path, http.RequestMethod.DELETE);
  }

  // ==================== 基础数据 ====================

  /** 访问区域。内容全部来自数据库，管理员改了这里立刻跟着变 */
  static getAreas(): Promise<ApiResult<Area[]>> {
    return NetworkService.get<Area[]>('/api/areas');
  }

  /** 访客选人第一步：有哪些楼栋 */
  static getBuildings(): Promise<ApiResult<string[]>> {
    return NetworkService.get<string[]>('/api/roster/buildings');
  }

  /** 访客选人第二步：该楼栋下有哪些人，按房间号选中后自动带出姓名 */
  static getRooms(building: string): Promise<ApiResult<RosterItem[]>> {
    return NetworkService.get<RosterItem[]>('/api/roster/rooms?building=' + encodeURIComponent(building));
  }

  // ==================== 访客 ====================

  static submitAppointment(app: Appointment): Promise<ApiResult<Appointment>> {
    return NetworkService.request<Appointment, Appointment>('/api/appointments/apply', http.RequestMethod.POST, app);
  }

  static getMyAppointments(): Promise<ApiResult<Appointment[]>> {
    return NetworkService.get<Appointment[]>('/api/appointments/history');
  }

  /** 单条预约详情，四角色共用（后端按角色判可见性） */
  static getAppointment(id: number): Promise<ApiResult<Appointment>> {
    return NetworkService.get<Appointment>('/api/appointments/' + id);
  }

  static adminCreateAppointment(app: Appointment): Promise<ApiResult<Appointment>> {
    return NetworkService.request<Appointment, Appointment>(
      '/api/appointments/admin/create', http.RequestMethod.POST, app);
  }

  static adminUpdateAppointment(id: number, app: Appointment): Promise<ApiResult<Record<string, string>>> {
    return NetworkService.request<Record<string, string>, Appointment>(
      '/api/appointments/admin/' + id, http.RequestMethod.PUT, app);
  }

  static adminDeleteAppointment(id: number): Promise<ApiResult<Record<string, string>>> {
    return NetworkService.del<Record<string, string>>('/api/appointments/admin/' + id);
  }

  /** 超时未离校等特殊情况，门卫按预约 id 直接登记离校，不用动态码 */
  static exitByAppointment(appointmentId: number, gateName: string): Promise<ApiResult<Record<string, string>>> {
    const body: Record<string, string> = { 'gateName': gateName };
    return NetworkService.post<Record<string, string>>('/api/gate/exit/' + appointmentId, body);
  }

  static cancelAppointment(id: number): Promise<ApiResult<Record<string, string>>> {
    return NetworkService.post<Record<string, string>>('/api/appointments/cancel/' + id);
  }

  /** 访客把自己列表里的一条记录删掉（后端只做隐藏标记） */
  static deleteAppointment(id: number): Promise<ApiResult<Record<string, string>>> {
    return NetworkService.del<Record<string, string>>('/api/appointments/' + id);
  }

  /** 取当前动态短码，5 分钟变一次 */
  static getCredential(id: number): Promise<ApiResult<Credential>> {
    return NetworkService.get<Credential>('/api/appointments/credential/' + id);
  }

  /**
   * 同一串动态码的二维码，返回可直接喂给 Image 的 data: URI。
   * 不能把 URL 直接交给 Image —— Image 组件带不了 Authorization 头，
   * 请求会被鉴权拦掉，所以得自己下下来转 base64。
   */
  static async getCredentialQrcode(id: number): Promise<string> {
    const httpRequest = http.createHttp();
    try {
      const headers: Record<string, string> = { 'Accept': '*/*' };
      const token = AppStorage.get<string>('token');
      if (token) {
        headers['Authorization'] = token;
      }

      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.GET,
        header: headers,
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        connectTimeout: 5000,
        readTimeout: 5000
      };

      const response = await httpRequest.request(
        NetworkService.BASE + '/api/appointments/credential/' + id + '/qrcode', options);
      if (response.responseCode !== 200) {
        return '';
      }

      const bytes = new Uint8Array(response.result as ArrayBuffer);
      const base64 = new util.Base64Helper().encodeToStringSync(bytes);
      return 'data:image/png;base64,' + base64;
    } catch (e) {
      console.error('[NETWORK] 取二维码失败: ' + JSON.stringify(e));
      return '';
    } finally {
      httpRequest.destroy();
    }
  }

  // ==================== 受访人 ====================

  static getHostPending(): Promise<ApiResult<Appointment[]>> {
    return NetworkService.get<Appointment[]>('/api/appointments/host/pending');
  }

  static getHostAll(): Promise<ApiResult<Appointment[]>> {
    return NetworkService.get<Appointment[]>('/api/appointments/host/all');
  }

  static hostConfirm(id: number): Promise<ApiResult<Record<string, string>>> {
    return NetworkService.post<Record<string, string>>('/api/appointments/host/confirm/' + id);
  }

  static hostReject(id: number, reason: string): Promise<ApiResult<Record<string, string>>> {
    const body: Record<string, string> = { 'reason': reason };
    return NetworkService.post<Record<string, string>>('/api/appointments/host/reject/' + id, body);
  }

  // ==================== 管理员：审批 ====================

  static getAdminPending(): Promise<ApiResult<Appointment[]>> {
    return NetworkService.get<Appointment[]>('/api/appointments/admin/pending');
  }

  static approveAppointment(id: number): Promise<ApiResult<Record<string, string>>> {
    return NetworkService.post<Record<string, string>>('/api/appointments/admin/approve/' + id);
  }

  static rejectAppointment(id: number, reason: string): Promise<ApiResult<Record<string, string>>> {
    const body: Record<string, string> = { 'reason': reason };
    return NetworkService.post<Record<string, string>>('/api/appointments/admin/reject/' + id, body);
  }

  // ==================== 管理员：区域 ====================

  static getAllAreas(): Promise<ApiResult<Area[]>> {
    return NetworkService.get<Area[]>('/api/areas/all');
  }

  static createArea(name: string, sortOrder: string): Promise<ApiResult<Record<string, string>>> {
    const body: Record<string, string> = { 'name': name, 'sortOrder': sortOrder };
    return NetworkService.post<Record<string, string>>('/api/areas', body);
  }

  static updateArea(id: number, name: string, enabled: string, sortOrder: string): Promise<ApiResult<Record<string, string>>> {
    const body: Record<string, string> = { 'name': name, 'enabled': enabled, 'sortOrder': sortOrder };
    return NetworkService.put<Record<string, string>>('/api/areas/' + id, body);
  }

  static deleteArea(id: number): Promise<ApiResult<Record<string, string>>> {
    return NetworkService.del<Record<string, string>>('/api/areas/' + id);
  }

  // ==================== 管理员：名册 ====================

  /**
   * 全校名册。访客预约时能选到谁，完全由这份名单决定；
   * 名单上没有的人，访客根本选不到，所以这是整个预约链路的源头数据。
   */
  static getAllRoster(): Promise<ApiResult<RosterItem[]>> {
    return NetworkService.get<RosterItem[]>('/api/roster/all');
  }

  static createRoster(code: string, name: string, type: string,
                      building: string, room: string): Promise<ApiResult<Record<string, string>>> {
    const body: Record<string, string> = {
      'code': code, 'name': name, 'type': type, 'building': building, 'room': room
    };
    return NetworkService.post<Record<string, string>>('/api/roster', body);
  }

  /** 只改资料，编号（登录账号）不允许改 */
  static updateRoster(id: number, name: string, type: string,
                      building: string, room: string): Promise<ApiResult<Record<string, string>>> {
    const body: Record<string, string> = {
      'name': name, 'type': type, 'building': building, 'room': room
    };
    return NetworkService.put<Record<string, string>>('/api/roster/' + id, body);
  }

  static deleteRoster(id: number): Promise<ApiResult<Record<string, string>>> {
    return NetworkService.del<Record<string, string>>('/api/roster/' + id);
  }

  // ==================== 管理员：异常工单 ====================

  static getExceptions(): Promise<ApiResult<ExceptionTicket[]>> {
    return NetworkService.get<ExceptionTicket[]>('/api/admin/exceptions');
  }

  /** action: RESOLVE 只处理 / WARN 警告访客 / BLACKLIST 拉入黑名单 */
  static handleException(id: number, note: string, action?: string): Promise<ApiResult<Record<string, string>>> {
    const body: Record<string, string> = { 'note': note, 'action': action || 'RESOLVE' };
    return NetworkService.post<Record<string, string>>('/api/admin/exceptions/handle/' + id, body);
  }

  /** 手动跑离校管控，演示用，不用真等到下午五点半 */
  static runSchedule(task: string): Promise<ApiResult<Record<string, string>>> {
    return NetworkService.post<Record<string, string>>('/api/admin/run-schedule?task=' + task);
  }

  // ==================== 门卫 ====================

  static verify(code: string, action: string, gateName: string): Promise<ApiResult<Record<string, string>>> {
    const body: Record<string, string> = { 'code': code, 'action': action, 'gateName': gateName };
    return NetworkService.post<Record<string, string>>('/api/gate/verify', body);
  }

  static getGateRecords(): Promise<ApiResult<AccessRecord[]>> {
    return NetworkService.get<AccessRecord[]>('/api/gate/records');
  }

  static getGateOverview(): Promise<ApiResult<GateOverview>> {
    return NetworkService.get<GateOverview>('/api/gate/overview');
  }

  static reportGateException(description: string, code?: string, appointmentId?: number):
    Promise<ApiResult<Record<string, string>>> {
    const body: Record<string, string> = { 'description': description };
    // 三个关联来源按优先级：明确选了访客 > 留着的通行码 > 不关联。
    // 有预约 id 管理员才能一键拉黑/警告
    if (appointmentId && appointmentId > 0) {
      body['appointmentId'] = appointmentId.toString();
    } else if (code) {
      body['code'] = code;
    }
    return NetworkService.post<Record<string, string>>('/api/gate/exception', body);
  }

  // ==================== 管理员：全部预约 / 访客画像 ====================

  /**
   * 全部预约单，可按状态筛。通行凭证发放靠它——
   * 原来管理员只看得到待审批那一小撮，访客手机没电时要调码根本找不到人。
   */
  static getAllAppointments(status: string): Promise<ApiResult<Appointment[]>> {
    const query: string = status ? '?status=' + status : '';
    return NetworkService.get<Appointment[]>('/api/appointments/admin/all' + query);
  }

  /** 审批时看这个访客的底细：来过几次、有没有异常记录、在不在黑名单 */
  static getVisitorProfile(phone: string): Promise<ApiResult<VisitorProfile>> {
    return NetworkService.get<VisitorProfile>(
      '/api/appointments/admin/visitor-profile?phone=' + encodeURIComponent(phone));
  }

  // ==================== 管理员：数据统计 ====================

  static getAdminStats(): Promise<ApiResult<AdminStats>> {
    return NetworkService.get<AdminStats>('/api/admin/stats');
  }

  // ==================== 管理员：预约时间设置 ====================

  static getBookingRules(): Promise<ApiResult<BookingRules>> {
    return NetworkService.get<BookingRules>('/api/admin/booking-rules');
  }

  static saveBookingRules(weekdays: string, dates: string): Promise<ApiResult<Record<string, string>>> {
    const body: Record<string, string> = { 'closedWeekdays': weekdays, 'closedDates': dates };
    return NetworkService.post<Record<string, string>>('/api/admin/booking-rules', body);
  }

  // ==================== 管理员：黑名单 ====================

  static getBlacklist(): Promise<ApiResult<BlacklistItem[]>> {
    return NetworkService.get<BlacklistItem[]>('/api/blacklist');
  }

  static addBlacklist(idCard: string, phone: string, reason: string): Promise<ApiResult<Record<string, string>>> {
    const body: Record<string, string> = { 'idCard': idCard, 'phone': phone, 'reason': reason };
    return NetworkService.post<Record<string, string>>('/api/blacklist', body);
  }

  static removeBlacklist(id: number): Promise<ApiResult<Record<string, string>>> {
    return NetworkService.del<Record<string, string>>('/api/blacklist/' + id);
  }

  static checkBlacklist(phone: string, idCard: string): Promise<ApiResult<BlacklistCheck>> {
    return NetworkService.get<BlacklistCheck>('/api/blacklist/check?phone=' + encodeURIComponent(phone)
      + '&idCard=' + encodeURIComponent(idCard));
  }

  // ==================== 管理员：账号管理 ====================

  static getUsers(role: string): Promise<ApiResult<UserItem[]>> {
    const query: string = role ? '?role=' + role : '';
    return NetworkService.get<UserItem[]>('/api/users/list' + query);
  }

  static createUser(username: string, password: string, role: string,
                    realName: string, phone: string): Promise<ApiResult<Record<string, string>>> {
    const body: Record<string, string> = {
      'username': username, 'password': password, 'role': role,
      'realName': realName, 'phone': phone
    };
    return NetworkService.post<Record<string, string>>('/api/users/create', body);
  }

  static toggleUser(username: string): Promise<ApiResult<Record<string, string>>> {
    return NetworkService.post<Record<string, string>>(
      '/api/users/toggle-status?username=' + encodeURIComponent(username));
  }

  static resetPassword(username: string, password: string): Promise<ApiResult<Record<string, string>>> {
    const body: Record<string, string> = { 'username': username, 'password': password };
    return NetworkService.post<Record<string, string>>('/api/users/reset-password', body);
  }

  /** 本人改密码，后端会吊销当前 token，改完要重新登录 */
  static changePassword(oldPassword: string, newPassword: string): Promise<ApiResult<Record<string, string>>> {
    const body: Record<string, string> = { 'oldPassword': oldPassword, 'newPassword': newPassword };
    return NetworkService.post<Record<string, string>>('/api/users/change-password', body);
  }

  /** 退出登录，让后端吊销当前 token */
  static logout(): Promise<ApiResult<Record<string, string>>> {
    return NetworkService.post<Record<string, string>>('/api/users/logout', {});
  }

  // ==================== 管理员：操作日志 ====================

  /** operation 传空串就是全部 */
  static getLogs(operation: string): Promise<ApiResult<VisitLogItem[]>> {
    const query: string = operation ? '?operation=' + operation : '';
    return NetworkService.get<VisitLogItem[]>('/api/admin/logs' + query);
  }

  // ==================== 受访人：异常上报 ====================

  /** 约的人来了但形迹可疑、或者有人冒名顶替，受访人从这里报给管理员 */
  static reportHostException(desc: string): Promise<ApiResult<Record<string, string>>> {
    const body: Record<string, string> = { 'reason': desc };
    return NetworkService.post<Record<string, string>>('/api/appointments/host/exception', body);
  }

  // ==================== 消息 ====================

  /** 访客自查拉黑状态：访客首页画「账号异常」横幅用 */
  static getMyBlacklistStatus(): Promise<ApiResult<MyBlacklistStatus>> {
    return NetworkService.get<MyBlacklistStatus>('/api/blacklist/my-status');
  }

  static getNotifications(): Promise<ApiResult<AppNotification[]>> {
    return NetworkService.get<AppNotification[]>('/api/notifications');
  }

  /**
   * 消息长轮询：请求会挂最多 30 秒，期间有新消息后端立刻返回。
   * 返回内容不用管（空数组），收到就当「有新消息了」这个信号，再去拉列表。
   */
  static waitNotifications(): Promise<ApiResult<Object[]>> {
    return NetworkService.request<Object[], Object>(
      '/api/notifications/wait', http.RequestMethod.GET, undefined, 40000);
  }

  static markNoticeRead(id: number): Promise<ApiResult<Record<string, string>>> {
    return NetworkService.post<Record<string, string>>('/api/notifications/read/' + id);
  }

  static markNoticeUnread(id: number): Promise<ApiResult<Record<string, string>>> {
    return NetworkService.post<Record<string, string>>('/api/notifications/unread/' + id);
  }

  // ==================== 校园公告 ====================

  static getAnnouncements(): Promise<ApiResult<Announcement[]>> {
    return NetworkService.get<Announcement[]>('/api/announcements');
  }

  static postAnnouncement(title: string, content: string, imageId: number = 0): Promise<ApiResult<Record<string, string>>> {
    const body: Record<string, string> = { 'title': title, 'content': content };
    if (imageId > 0) {
      body['imageId'] = imageId.toString();
    }
    return NetworkService.post<Record<string, string>>('/api/announcements', body);
  }

  static deleteAnnouncement(id: number): Promise<ApiResult<Record<string, string>>> {
    return NetworkService.del<Record<string, string>>('/api/announcements/' + id);
  }

  static getAnnouncement(id: number): Promise<ApiResult<Announcement>> {
    return NetworkService.get<Announcement>('/api/announcements/' + id);
  }

  /** 上传公告配图，返回图片 id（后端存库） */
  static uploadAnnouncementImage(dataBase64: string, contentType: string): Promise<ApiResult<Record<string, string>>> {
    const body: Record<string, string> = { 'data': dataBase64, 'contentType': contentType };
    return NetworkService.post<Record<string, string>>('/api/announcements/upload', body);
  }

  /**
   * 项目文件夹里的候选配图（具体目录由后端接口的 dir 字段返回，
   * 默认是项目根目录下的 announcement_images，后端自动向上探测，不写死盘符）。
   * 模拟器看不到电脑文件系统，这条是「从电脑选图」的桥。
   */
  static getLocalImages(): Promise<ApiResult<Record<string, Object>>> {
    return NetworkService.get<Record<string, Object>>('/api/announcements/local-images');
  }

  static importLocalImage(name: string): Promise<ApiResult<Record<string, string>>> {
    const body: Record<string, string> = { 'name': name };
    return NetworkService.post<Record<string, string>>('/api/announcements/local-images/import', body);
  }

  /** 配图转成 data URL。Image 组件带不了 Authorization 头，只能自己下 */
  static async getAnnouncementImage(id: number): Promise<string> {
    const httpRequest = http.createHttp();
    try {
      const headers: Record<string, string> = { 'Accept': '*/*' };
      const token = AppStorage.get<string>('token');
      if (token) {
        headers['Authorization'] = token;
      }
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.GET,
        header: headers,
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        connectTimeout: 5000,
        readTimeout: 10000
      };
      const response = await httpRequest.request(
        NetworkService.BASE + '/api/announcements/image/' + id, options);
      if (response.responseCode !== 200) {
        return '';
      }
      const bytes = new Uint8Array(response.result as ArrayBuffer);
      const base64 = new util.Base64Helper().encodeToStringSync(bytes);
      return 'data:image/jpeg;base64,' + base64;
    } catch (e) {
      console.error('[NETWORK] 公告图片下载失败: ' + JSON.stringify(e));
      return '';
    } finally {
      httpRequest.destroy();
    }
  }
}
