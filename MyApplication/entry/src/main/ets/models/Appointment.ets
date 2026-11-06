export class Appointment {
  id?: number;
  visitorName: string;
  visitorPhone: string;
  visitorIdCard: string;
  hostName: string;
  hostPhone: string;
  /** 受访人账号。预约按它精确投递，不再靠楼栋房号字符串匹配 */
  hostUsername: string = '';
  /** 访问区域 id，指向 areas 表。由访客自选，与受访人住处无关 */
  areaId?: number;
  /** 区域名称，后端按 areaId 反查后返回 */
  areaName?: string;
  dormBuilding: string;
  dormRoom: string;
  visitReason: string;
  visitDate: string;
  visitTimeStart: string;
  visitTimeEnd: string;
  status?: string;
  passCode?: string;
  rejectReason?: string;
  username: string = '';
  createdAt?: string;
  /** 实际进校 / 离校时间，详情接口从进出记录里带出来 */
  enterTime?: string;
  exitTime?: string;

  constructor(
    visitorName: string = '',
    visitorPhone: string = '',
    visitorIdCard: string = '',
    hostName: string = '',
    hostPhone: string = '',
    dormBuilding: string = '',
    dormRoom: string = '',
    visitReason: string = '',
    visitDate: string = '',
    visitTimeStart: string = '',
    visitTimeEnd: string = '',
    passCode: string = ''
  ) {
    this.visitorName = visitorName;
    this.visitorPhone = visitorPhone;
    this.visitorIdCard = visitorIdCard;
    this.hostName = hostName;
    this.hostPhone = hostPhone;
    this.dormBuilding = dormBuilding;
    this.dormRoom = dormRoom;
    this.visitReason = visitReason;
    this.visitDate = visitDate;
    this.visitTimeStart = visitTimeStart;
    this.visitTimeEnd = visitTimeEnd;
    this.passCode = passCode;
  }
}
