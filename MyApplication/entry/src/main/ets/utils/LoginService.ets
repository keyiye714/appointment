import http from '@ohos.net.http';
import { NetworkService } from './NetworkService';

export interface LoginResult {
  status: string;
  role?: string;
  username?: string;
  realName?: string;
  message?: string;
  building?: string;
  roomNumber?: string;
  /** 登录成功后签发，后续请求靠它鉴权 */
  token?: string;
}

export interface RegisterParams {
  password: string;
  /** VISITOR 访客 / HOST 受访人。门卫和管理员不开放自助注册 */
  role: string;
  realName?: string;
  /** 必填。访客的账号名就是它，也是登录凭据 */
  phone?: string;
  /** 受访人注册必填：学号或工号，用于比对名册，同时作为账号名 */
  code?: string;
}

export class LoginService {
  /** account 可以是学号、手机号或用户名，后端依次按账号名和手机号匹配 */
  static async login(account: string, password: string): Promise<LoginResult> {
    // ArkTS 不允许把对象字面量直接当参数传，必须先落到带类型的变量上
    const body: Record<string, string> = { 'username': account, 'password': password };
    const res = await NetworkService.request<LoginResult, Record<string, string>>(
      '/api/users/login', http.RequestMethod.POST, body);

    if (res.ok && res.data) {
      return res.data;
    }
    return { status: 'fail', message: res.message };
  }

  static async register(params: RegisterParams): Promise<LoginResult> {
    const res = await NetworkService.request<LoginResult, RegisterParams>(
      '/api/users/register', http.RequestMethod.POST, params);

    if (res.ok && res.data) {
      return res.data;
    }
    return { status: 'fail', message: res.message };
  }
}
