import dataPreferences from '@ohos.data.preferences';
import { common } from '@kit.AbilityKit';

/**
 * 本机登录过的账号记录（Preferences 持久化），供「切换账号」页展示。
 * 微信式体验：登录过谁，列表里就有谁；切换时用记录的密码直接重登，不用手输。
 */
export interface SavedAccount {
  /** 账号名（学号/手机号/用户名） */
  username: string;
  /** 留存密码用于一键切换（演示应用本地留存，正式产品应走服务端会话） */
  password: string;
  realName: string;
  role: string;
}

export class AccountStore {
  private static readonly STORE_NAME: string = 'account_history';
  private static readonly KEY: string = 'accounts';

  /** 登录成功后记一笔：同账号去重，最近登录的排最前 */
  static async save(context: common.Context, acct: SavedAccount): Promise<void> {
    const list = await AccountStore.load(context);
    const others = list.filter((a: SavedAccount) => a.username !== acct.username);
    others.unshift(acct);
    const store = await dataPreferences.getPreferences(context, { name: AccountStore.STORE_NAME });
    store.putSync(AccountStore.KEY, JSON.stringify(others));
    store.flushSync();
  }

  /** 读取全部记录 */
  static async load(context: common.Context): Promise<SavedAccount[]> {
    const store = await dataPreferences.getPreferences(context, { name: AccountStore.STORE_NAME });
    const raw = store.getSync(AccountStore.KEY, '[]') as string;
    try {
      const arr: Array<SavedAccount> = JSON.parse(raw) as Array<SavedAccount>;
      return arr.filter((a: SavedAccount) => !!a.username);
    } catch (e) {
      return [];
    }
  }

  /** 删除某条记录（长按账号行触发） */
  static async remove(context: common.Context, username: string): Promise<void> {
    const list = await AccountStore.load(context);
    const others = list.filter((a: SavedAccount) => a.username !== username);
    const store = await dataPreferences.getPreferences(context, { name: AccountStore.STORE_NAME });
    store.putSync(AccountStore.KEY, JSON.stringify(others));
    store.flushSync();
  }
}
