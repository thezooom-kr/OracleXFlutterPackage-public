import '../oraclex_error.dart';

class OracleXSpec {
  const OracleXSpec._();

  static const String sdkVersion = '1.6.10';
  static const String oraclexCompat = '1.6.10';
  static const String bridgeChannelName = 'OracleXBridge';
  static const String bridgeInternalChannelName = '__OracleXBridge__';
  static const String logTag = 'OracleXSDK';
  static const int maxUserIdLength = 128;
  static const String zerosUuid = '00000000-0000-0000-0000-000000000000';

  static const String baseUrlProduction = 'https://webview.oraclink.com';
  static const String baseUrlStaging = 'https://webview.oraclink.dev';
  static const String baseUrlDirect =
      'https://badongsch2.cafe24.com/thezooom/sample5.html';

  static const String errorUrlProduction =
      'https://media-api.oraclink.com/error-report';
  static const String errorUrlStaging =
      'https://media-api.oraclink.dev/error-report';
  static const String errorUrlDirect =
      'https://badongsch2.cafe24.com/thezooom/error-report.php';

  static const List<String> baseUrls = [
    baseUrlProduction,
    baseUrlStaging,
    baseUrlDirect,
  ];

  static const List<String> errorUrls = [
    errorUrlProduction,
    errorUrlStaging,
    errorUrlDirect,
  ];

  static const String postKeyChannelUuid = 'channelUuid';
  static const String postKeyChannelUserId = 'channelUserId';
  static const String postKeyAdid = 'adid';
  static const String postKeyTimestamp = 'timestamp';
  static const String postKeyNonce = 'nonce';
  static const String postKeyDeviceOs = 'deviceOs';
  static const String postKeyDeviceOsVersion = 'deviceOsVersion';
  static const String postKeyDeviceModel = 'deviceModel';

  static const String postKeyCampaignId = 'campaignId';

  static const String postKeyInitTab = 'initTab';

  static const String postKeyInitCategory = 'initCategory';

  static const List<String> postBodyKeys = [
    postKeyChannelUuid,
    postKeyChannelUserId,
    postKeyAdid,
    postKeyTimestamp,
    postKeyNonce,
    postKeyDeviceOs,
    postKeyDeviceOsVersion,
    postKeyDeviceModel,
    postKeyCampaignId,
    postKeyInitTab,
    postKeyInitCategory,
  ];

  static const String errorReportKeyChannelUuid = 'channelUuid';
  static const String errorReportKeyErrorCode = 'errorCode';
  static const String errorReportKeyErrorDetail = 'errorDetail';
  static const String errorReportKeySdkVersion = 'sdkVersion';
  static const String errorReportKeyDeviceOs = 'deviceOs';
  static const String errorReportKeyDeviceOsVersion = 'deviceOsVersion';
  static const String errorReportKeyDeviceModel = 'deviceModel';
  static const String errorReportKeyTimestamp = 'timestamp';

  static const List<String> errorReportBodyKeys = [
    errorReportKeyChannelUuid,
    errorReportKeyErrorCode,
    errorReportKeyErrorDetail,
    errorReportKeySdkVersion,
    errorReportKeyDeviceOs,
    errorReportKeyDeviceOsVersion,
    errorReportKeyDeviceModel,
    errorReportKeyTimestamp,
  ];

  static const String actionClose = 'close';
  static const String actionError = 'error';
  static const String actionOpenExternal = 'openExternal';
  static const String actionCampaignDrawerIsOpen = 'campaignDrawerIsOpen';
  static const String actionCampaignModalIsOpen = 'campaignModalIsOpen';
  static const String actionIsAppInstalled = 'isAppInstalled';
  static const String actionIsCommonPageOpen = 'isCommonPageOpen';

  static const String jsCampaignDrawerClose = 'campaignDrawerClose()';
  static const String jsCampaignModalClose = 'campaignModalClose()';
  static const String jsCommonPageClose = 'commonPageClose()';
  static const String jsOnReceiveAppInstall = 'onReceiveAppInstallStatus';
  static const String jsNativeDataObject = 'OracleXNativeData';

  static const List<String> webToDartBridgeActionNames = [
    actionClose,
    actionError,
    actionOpenExternal,
    actionCampaignDrawerIsOpen,
    actionCampaignModalIsOpen,
    actionIsAppInstalled,
    actionIsCommonPageOpen,
  ];

  static const List<String> dartToWebBridgeActionNames = [
    jsNativeDataObject,
    jsCampaignDrawerClose,
    jsCampaignModalClose,
    jsCommonPageClose,
    jsOnReceiveAppInstall,
  ];

  static const List<String> bridgeActionNames = webToDartBridgeActionNames;

  static const List<String> allBridgeActionNames = [
    ...webToDartBridgeActionNames,
    ...dartToWebBridgeActionNames,
  ];
}

enum OracleXErrorCode {
  invalidAppKey(1001, 'INVALID_APP_KEY', '유효하지 않은 앱 키입니다.'),
  invalidUserId(1002, 'INVALID_USER_ID', '유효하지 않은 사용자 ID입니다.'),
  sdkNotInitialized(1003, 'SDK_NOT_INITIALIZED', 'SDK가 초기화되지 않았습니다.'),
  sdkAlreadyInitialized(1004, 'SDK_ALREADY_INITIALIZED', 'SDK가 이미 초기화되었습니다.'),
  webviewLoadFailed(2001, 'WEBVIEW_LOAD_FAILED', '오퍼월 페이지를 불러올 수 없습니다.'),
  webviewRenderError(2002, 'WEBVIEW_RENDER_ERROR', '오퍼월 화면 표시 중 오류가 발생했습니다.'),
  webviewSslError(2003, 'WEBVIEW_SSL_ERROR', '보안 연결에 실패했습니다.'),
  networkNotAvailable(3001, 'NETWORK_NOT_AVAILABLE', '네트워크 연결을 확인해 주세요.'),
  networkTimeout(3002, 'NETWORK_TIMEOUT', '네트워크 연결 시간이 초과되었습니다.'),
  bridgeNotAvailable(4001, 'BRIDGE_NOT_AVAILABLE', 'Bridge 연결에 실패했습니다.'),
  bridgeMessageParseError(
    4002,
    'BRIDGE_MESSAGE_PARSE_ERROR',
    'Bridge 메시지 처리 중 오류가 발생했습니다.',
  ),
  webError(5001, 'WEB_ERROR', '웹 오류가 발생했습니다.');

  const OracleXErrorCode(this.code, this.constantName, this.defaultMessage);

  final int code;
  final String constantName;
  final String defaultMessage;

  String get message => defaultMessage;

  bool get shouldAutoDisplay {
    return (code >= 2000 && code < 4000) || (code >= 5000 && code < 6000);
  }

  bool get autoDisplay => shouldAutoDisplay;

  bool get shouldReport => code >= 2000 && code < 6000;

  OracleXError toError({String? detail, String? message}) {
    return OracleXError(
      code: code,
      message: message ?? defaultMessage,
      detail: detail,
    );
  }

  static OracleXErrorCode? fromCode(int code) {
    for (final errorCode in values) {
      if (errorCode.code == code) {
        return errorCode;
      }
    }
    return null;
  }
}
