unit URoutes;

interface

procedure RegisterRoutes;

implementation

uses
  System.JSON,
  System.SysUtils,
  System.DateUtils,
  System.Classes,
  System.StrUtils,
  Horse,
  DMConnec,
  FireDAC.Comp.Client,
  FireDAC.Stan.Param;

function NextId(const ASQL: string; const AConn: TFDConnection; const AField: string): Integer;
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  try
    Q.Connection := AConn;
    Q.SQL.Text := ASQL;
    Q.Open;
    Result := Q.FieldByName(AField).AsInteger;
  finally
    Q.Free;
  end;
end;

procedure RegisterRoutes;
begin
  THorse.Get('/ping',
    procedure(Req: THorseRequest; Res: THorseResponse)
    begin
      Res.Send('pong');
    end);

  // DEPOT: contador de containers com status DI
  THorse.Get('/depot/contador',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LQry: TFDQuery;
      LConn: TFDConnection;
      LBody: TJSONObject;
      LCount: Integer;
    begin
      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;

      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text :=
          'select count(tabcontainer.nocontainer) as nocontainer ' +
          'from tabcontainer ' +
          'where tabcontainer.status = ''DI''';
        LQry.Open;
        LCount := LQry.FieldByName('nocontainer').AsInteger;

        LBody := TJSONObject.Create;
        LBody.AddPair('nocontainer', TJSONNumber.Create(LCount));
        // THorse serializa o JSON; evitar Free para nao liberar antes da resposta
        Res.Send<TJSONObject>(LBody);
      finally
        LQry.Free;
      end;
    end);

  // DEPOT: listar containers com status DI e dados relacionados
  THorse.Get('/depot/listarContainer',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LQry: TFDQuery;
      LConn: TFDConnection;
      LArr: TJSONArray;
      LObj: TJSONObject;
    begin
      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;

      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text :=
          ' select ' +
          ' tabcontainer.nocontainer, ' +
          ' tabcontainer.container, ' +
          ' tabcontainer.dataentrada, ' +
          ' TABTIPCONT.nomtipcont, ' +
          ' tabespeciecntr.nomespeciecntr, ' +
          ' tabarmdepot.noarmdepot, ' +
          ' tabcontainer.end_rua, ' +
          ' tabcontainer.end_bloco, ' +
          ' tabcontainer.end_nivel, ' +
          ' CAST(nomcli AS varchar(60) character SET WIN1252) nomcli ' +
          ' from tabcontainer ' +
          ' left outer join tabarmdepot on tabarmdepot.noarmdepot = tabcontainer.noarmdepot ' +
          ' left outer join TABTIPCONT on TABTIPCONT.NOTIPCONT = TABCONTAINER.notipcont ' +
          ' left outer join tabespeciecntr on tabespeciecntr.noespeciecntr = TABCONTAINER.noespeciecntr ' +
          ' left outer join tabcli on tabcli.nocli = tabcontainer.nocli ' +
          ' where tabcontainer.status = ''DI'' ';
        LQry.Open;

        LArr := TJSONArray.Create;
        while not LQry.Eof do
        begin
          LObj := TJSONObject.Create;
          LObj.AddPair('nocontainer', LQry.FieldByName('nocontainer').AsString);
          LObj.AddPair('container', LQry.FieldByName('container').AsString);
          LObj.AddPair('dataentrada', LQry.FieldByName('dataentrada').AsString);
          LObj.AddPair('nomtipcont', LQry.FieldByName('nomtipcont').AsString);
          LObj.AddPair('nomespeciecntr', LQry.FieldByName('nomespeciecntr').AsString);
          LObj.AddPair('noarmdepot', LQry.FieldByName('noarmdepot').AsString);
          LObj.AddPair('end_rua', LQry.FieldByName('end_rua').AsString);
          LObj.AddPair('end_bloco', LQry.FieldByName('end_bloco').AsString);
          LObj.AddPair('end_nivel', LQry.FieldByName('end_nivel').AsString);
          LObj.AddPair('nomcli', LQry.FieldByName('nomcli').AsString);
          LArr.AddElement(LObj);
          LQry.Next;
        end;

        Res.Send<TJSONArray>(LArr);
      finally
        LQry.Free;
      end;
    end);

  // DEPOT: atualizar endere?o do container
  THorse.Post('/depot/enderecar',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LJson: TJSONObject;
      LRua, LBloco, LNivel, LNoContainer: string;
      LQry: TFDQuery;
      LConn: TFDConnection;
      LResult: TJSONObject;
    begin
      LJson := Req.Body<TJSONObject>;
      if LJson = nil then
      begin
        Res.Status(400).Send('Corpo JSON inv?lido');
        Exit;
      end;

      LRua := LJson.GetValue<string>('end_rua', '');
      LBloco := LJson.GetValue<string>('end_bloco', '');
      LNivel := LJson.GetValue<string>('end_nivel', '');
      LNoContainer := LJson.GetValue<string>('nocontainer', '');

      if LRua = '' then
      begin
        Res.Status(400).Send('Precisa ser informado um end_rua');
        Exit;
      end;
      if LBloco = '' then
      begin
        Res.Status(400).Send('Precisa ser informado um end_bloco');
        Exit;
      end;
      if LNivel = '' then
      begin
        Res.Status(400).Send('Precisa ser informado um end_nivel');
        Exit;
      end;
      if LNoContainer = '' then
      begin
        Res.Status(400).Send('Precisa ser informado um nocontainer');
        Exit;
      end;

      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;

      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text :=
          'UPDATE TABCONTAINER ' +
          'SET end_rua = :end_rua, ' +
          '    end_bloco = :end_bloco, ' +
          '    end_nivel = :end_nivel ' +
          'WHERE nocontainer = :nocontainer ' +
          'RETURNING nocontainer';
        LQry.ParamByName('end_rua').AsString := LRua;
        LQry.ParamByName('end_bloco').AsString := LBloco;
        LQry.ParamByName('end_nivel').AsString := LNivel;
        LQry.ParamByName('nocontainer').AsString := LNoContainer;
        LQry.Open;

        LResult := TJSONObject.Create;
        if not LQry.Eof then
          LResult.AddPair('nocontainer', LQry.FieldByName('nocontainer').AsString)
        else
          LResult.AddPair('nocontainer', '');

        Res.Send<TJSONObject>(LResult);
      finally
        LQry.Free;
      end;
    end);

  // FROTA: inserir login de frota
  THorse.Post('/frota/inserirLogin',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LJson: TJSONObject;
      LPlaca, LTipo, LCpfMot, LDataLogin: string;
      LQry: TFDQuery;
      LConn: TFDConnection;
      LId: Integer;
      LResult: TJSONObject;
    begin
      LJson := Req.Body<TJSONObject>;
      if LJson = nil then
      begin
        Res.Status(400).Send('Corpo JSON inv?lido');
        Exit;
      end;

      LPlaca := LJson.GetValue<string>('placa', '');
      LTipo := LJson.GetValue<string>('tipo', '');
      LCpfMot := LJson.GetValue<string>('cpfmot', '');
      LDataLogin := LJson.GetValue<string>('datalogin', '');

      if (LCpfMot = '') or (LTipo = '') or (LDataLogin = '') then
      begin
        Res.Status(400).Send('Campos obrigat?rios: cpfmot, tipo, datalogin');
        Exit;
      end;

      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;

      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        // obtem proximo id
        LQry.SQL.Text := 'select COALESCE(MAX(nologinapp),0)+1 as nextid from tabfro_login_app';
        LQry.Open;
        LId := LQry.FieldByName('nextid').AsInteger;
        LQry.Close;

        LQry.SQL.Text :=
          'INSERT INTO tabfro_login_app (nologinapp, placa, cpfmot, tipo, datalogin) ' +
          'VALUES (:nologinapp, :placa, :cpfmot, :tipo, :datalogin) ' +
          'RETURNING nologinapp, placa, cpfmot, tipo, datalogin';
        LQry.ParamByName('nologinapp').AsInteger := LId;
        if LPlaca <> '' then
          LQry.ParamByName('placa').AsString := LPlaca
        else
          LQry.ParamByName('placa').Clear;
        LQry.ParamByName('cpfmot').AsString := LCpfMot;
        LQry.ParamByName('tipo').AsString := LTipo;
        LQry.ParamByName('datalogin').AsString := LDataLogin;
        LQry.Open;

        LResult := TJSONObject.Create;
        LResult.AddPair('nologinapp', LQry.FieldByName('nologinapp').AsString);
        LResult.AddPair('placa', LQry.FieldByName('placa').AsString);
        LResult.AddPair('cpfmot', LQry.FieldByName('cpfmot').AsString);
        LResult.AddPair('tipo', LQry.FieldByName('tipo').AsString);
        LResult.AddPair('datalogin', LQry.FieldByName('datalogin').AsString);
        Res.Send<TJSONObject>(LResult);
      finally
        LQry.Free;
      end;
    end);

  // FROTA: listar logins com filtros opcionais
  THorse.Post('/frota/listarLogin',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LJson: TJSONObject;
      LPlaca, LCpfMot, LDataIni, LDataFin: string;
      LQry: TFDQuery;
      LConn: TFDConnection;
      LArr: TJSONArray;
      LObj: TJSONObject;
      LWhere: TStringList;
    begin
      LJson := Req.Body<TJSONObject>;
      if LJson = nil then
      begin
        Res.Status(400).Send('Corpo JSON inv?lido');
        Exit;
      end;

      LPlaca := LJson.GetValue<string>('placa', '');
      LCpfMot := LJson.GetValue<string>('cpfmot', '');
      LDataIni := LJson.GetValue<string>('data_ini', '');
      LDataFin := LJson.GetValue<string>('data_fin', '');

      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;

      LQry := TFDQuery.Create(nil);
      LWhere := TStringList.Create;
      try
        LQry.Connection := LConn;
        LQry.SQL.Add('SELECT nologinapp, placa, cpfmot, tipo, datalogin');
        LQry.SQL.Add('FROM tabfro_login_app');

        if LPlaca <> '' then
        begin
          LWhere.Add('placa = :placa');
          LQry.ParamByName('placa').AsString := LPlaca;
        end;
        if LCpfMot <> '' then
        begin
          LWhere.Add('cpfmot = :cpfmot');
          LQry.ParamByName('cpfmot').AsString := LCpfMot;
        end;
        if (LDataIni <> '') and (LDataFin <> '') then
        begin
          LWhere.Add('datalogin BETWEEN :data_ini AND :data_fin');
          LQry.ParamByName('data_ini').AsString := LDataIni;
          LQry.ParamByName('data_fin').AsString := LDataFin;
        end;

        if LWhere.Count > 0 then
          LQry.SQL.Add('WHERE ' + StringReplace(LWhere.Text, sLineBreak, ' AND ', [rfReplaceAll]));

        LQry.Open;

        LArr := TJSONArray.Create;
        while not LQry.Eof do
        begin
          LObj := TJSONObject.Create;
          LObj.AddPair('nologinapp', LQry.FieldByName('nologinapp').AsString);
          LObj.AddPair('placa', LQry.FieldByName('placa').AsString);
          LObj.AddPair('cpfmot', LQry.FieldByName('cpfmot').AsString);
          LObj.AddPair('tipo', LQry.FieldByName('tipo').AsString);
          LObj.AddPair('datalogin', LQry.FieldByName('datalogin').AsString);
          LArr.AddElement(LObj);
          LQry.Next;
        end;

        Res.Send<TJSONArray>(LArr);
      finally
        LWhere.Free;
        LQry.Free;
      end;
    end);

  // FROTA: listar localiza??o das ?ltimas 24h (ou por placa)
  THorse.Post('/frota/listarLocalizacao',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LJson: TJSONObject;
      LPlaca: string;
      LDateBegin, LDateEnd: string;
      LQry: TFDQuery;
      LConn: TFDConnection;
      LArr: TJSONArray;
      LObj: TJSONObject;
    begin
      LJson := Req.Body<TJSONObject>;
      if LJson <> nil then
        LPlaca := LJson.GetValue<string>('placa', '')
      else
        LPlaca := '';

      LDateEnd := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
      LDateBegin := FormatDateTime('yyyy-mm-dd hh:nn:ss', IncDay(Now, -1));

      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;

      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text :=
          'SELECT NOGPS, PLACA, LATITUDE, LONGITUDE, DATAPOSICAO, DATAREG, CIDADE, UF, RUA, ODOMETRO, IDVEICULO, IDPACOTE ' +
          'FROM tabfro_gps ' +
          'WHERE DATAPOSICAO BETWEEN :data_ini AND :data_fin';
        LQry.ParamByName('data_ini').AsString := LDateBegin;
        LQry.ParamByName('data_fin').AsString := LDateEnd;
        if LPlaca <> '' then
        begin
          LQry.SQL.Add('AND PLACA = :placa');
          LQry.ParamByName('placa').AsString := LPlaca;
        end;
        LQry.Open;

        LArr := TJSONArray.Create;
        while not LQry.Eof do
        begin
          LObj := TJSONObject.Create;
          LObj.AddPair('NOGPS', LQry.FieldByName('NOGPS').AsString);
          LObj.AddPair('PLACA', LQry.FieldByName('PLACA').AsString);
          LObj.AddPair('LATITUDE', LQry.FieldByName('LATITUDE').AsString);
          LObj.AddPair('LONGITUDE', LQry.FieldByName('LONGITUDE').AsString);
          LObj.AddPair('DATAPOSICAO', LQry.FieldByName('DATAPOSICAO').AsString);
          LObj.AddPair('DATAREG', LQry.FieldByName('DATAREG').AsString);
          LObj.AddPair('CIDADE', LQry.FieldByName('CIDADE').AsString);
          LObj.AddPair('UF', LQry.FieldByName('UF').AsString);
          LObj.AddPair('RUA', LQry.FieldByName('RUA').AsString);
          LObj.AddPair('ODOMETRO', LQry.FieldByName('ODOMETRO').AsString);
          LObj.AddPair('IDVEICULO', LQry.FieldByName('IDVEICULO').AsString);
          LObj.AddPair('IDPACOTE', LQry.FieldByName('IDPACOTE').AsString);
          LArr.AddElement(LObj);
          LQry.Next;
        end;

        Res.Send<TJSONArray>(LArr);
      finally
        LQry.Free;
      end;
    end);

  // FROTA: inserir localiza??o
  THorse.Post('/frota/inserirLocalizacao',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LJson: TJSONObject;
      LPlaca, LLatitude, LLongitude, LDataReg, LDataPosicao, LCidade, LUF, LRua: string;
      LQry: TFDQuery;
      LConn: TFDConnection;
      LId: Integer;
      LResult: TJSONObject;
    begin
      LJson := Req.Body<TJSONObject>;
      if LJson = nil then
      begin
        Res.Status(400).Send('Corpo JSON inv?lido');
        Exit;
      end;

      LPlaca := LJson.GetValue<string>('placa', '');
      LLatitude := LJson.GetValue<string>('latitude', '');
      LLongitude := LJson.GetValue<string>('longitude', '');
      LDataReg := LJson.GetValue<string>('datareg', '');
      LDataPosicao := LJson.GetValue<string>('dataposicao', '');
      LCidade := LJson.GetValue<string>('cidade', '');
      LUF := LJson.GetValue<string>('uf', '');
      LRua := LJson.GetValue<string>('rua', '');

      if (LPlaca = '') or (LLatitude = '') or (LLongitude = '') or
         (LDataReg = '') or (LDataPosicao = '') or (LCidade = '') or (LUF = '') or (LRua = '') then
      begin
        Res.Status(400).Send('Campos obrigat?rios: placa, latitude, longitude, datareg, dataposicao, cidade, uf, rua');
        Exit;
      end;

      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;

      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text := 'select COALESCE(MAX(NOGPS),0)+1 as nextid from tabfro_gps';
        LQry.Open;
        LId := LQry.FieldByName('nextid').AsInteger;
        LQry.Close;

        LQry.SQL.Text :=
          'INSERT INTO tabfro_gps ' +
          '(NOGPS, PLACA, LATITUDE, LONGITUDE, DATAPOSICAO, DATAREG, CIDADE, UF, RUA, ODOMETRO, IDVEICULO, IDPACOTE) ' +
          'VALUES (:NOGPS, :PLACA, :LATITUDE, :LONGITUDE, :DATAPOSICAO, :DATAREG, :CIDADE, :UF, :RUA, NULL, NULL, NULL) ' +
          'RETURNING NOGPS, PLACA, LATITUDE, LONGITUDE, DATAPOSICAO, DATAREG, CIDADE, UF, RUA, ODOMETRO, IDVEICULO, IDPACOTE';
        LQry.ParamByName('NOGPS').AsInteger := LId;
        LQry.ParamByName('PLACA').AsString := LPlaca;
        LQry.ParamByName('LATITUDE').AsString := LLatitude;
        LQry.ParamByName('LONGITUDE').AsString := LLongitude;
        LQry.ParamByName('DATAPOSICAO').AsString := LDataPosicao;
        LQry.ParamByName('DATAREG').AsString := LDataReg;
        LQry.ParamByName('CIDADE').AsString := LCidade;
        LQry.ParamByName('UF').AsString := LUF;
        LQry.ParamByName('RUA').AsString := LRua;
        LQry.Open;

        LResult := TJSONObject.Create;
        LResult.AddPair('NOGPS', LQry.FieldByName('NOGPS').AsString);
        LResult.AddPair('PLACA', LQry.FieldByName('PLACA').AsString);
        LResult.AddPair('LATITUDE', LQry.FieldByName('LATITUDE').AsString);
        LResult.AddPair('LONGITUDE', LQry.FieldByName('LONGITUDE').AsString);
        LResult.AddPair('DATAPOSICAO', LQry.FieldByName('DATAPOSICAO').AsString);
        LResult.AddPair('DATAREG', LQry.FieldByName('DATAREG').AsString);
        LResult.AddPair('CIDADE', LQry.FieldByName('CIDADE').AsString);
        LResult.AddPair('UF', LQry.FieldByName('UF').AsString);
        LResult.AddPair('RUA', LQry.FieldByName('RUA').AsString);
        LResult.AddPair('ODOMETRO', LQry.FieldByName('ODOMETRO').AsString);
        LResult.AddPair('IDVEICULO', LQry.FieldByName('IDVEICULO').AsString);
        LResult.AddPair('IDPACOTE', LQry.FieldByName('IDPACOTE').AsString);

        Res.Send<TJSONObject>(LResult);
      finally
        LQry.Free;
      end;
    end);

  // FROTA: obter chassi por placa
  THorse.Post('/frota/obterChassi',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LJson: TJSONObject;
      LPlaca: string;
      LConn: TFDConnection;
      LQry: TFDQuery;
      LRes: TJSONObject;
    begin
      LJson := Req.Body<TJSONObject>;
      if (LJson = nil) or (LJson.GetValue<string>('placa', '') = '') then
      begin
        Res.Status(400).Send('Campo placa ? obrigat?rio');
        Exit;
      end;
      LPlaca := LJson.GetValue<string>('placa', '');

      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;

      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text := 'SELECT chassi FROM tabfro WHERE placa = :placa';
        LQry.ParamByName('placa').AsString := LPlaca;
        LQry.Open;
        LRes := TJSONObject.Create;
        if not LQry.Eof then
          LRes.AddPair('chassi', LQry.FieldByName('chassi').AsString)
        else
          LRes.AddPair('chassi', '');
        Res.Send<TJSONObject>(LRes);
      finally
        LQry.Free;
      end;
    end);

  // FROTA: listar pneus
  THorse.Get('/frota/listarPneus',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LConn: TFDConnection;
      LQry: TFDQuery;
      LArr: TJSONArray;
      LObj: TJSONObject;
    begin
      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;

      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text := 'select nopneu, placa, km, situacao from tabpneu';
        LQry.Open;
        LArr := TJSONArray.Create;
        while not LQry.Eof do
        begin
          LObj := TJSONObject.Create;
          LObj.AddPair('nopneu', LQry.FieldByName('nopneu').AsString);
          LObj.AddPair('placa', LQry.FieldByName('placa').AsString);
          LObj.AddPair('km', LQry.FieldByName('km').AsString);
          LObj.AddPair('situacao', LQry.FieldByName('situacao').AsString);
          LArr.AddElement(LObj);
          LQry.Next;
        end;
        Res.Send<TJSONArray>(LArr);
      finally
        LQry.Free;
      end;
    end);

  // FROTA: listar manuten??es (simples)
  THorse.Get('/frota/listarManut',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LConn: TFDConnection;
      LQry: TFDQuery;
      LArr: TJSONArray;
      LObj: TJSONObject;
    begin
      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;
      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text := 'select first 200 nomanut, placa, data, dataini, datafin, situacao from tabmanut order by nomanut desc';
        LQry.Open;
        LArr := TJSONArray.Create;
        while not LQry.Eof do
        begin
          LObj := TJSONObject.Create;
          LObj.AddPair('nomanut', LQry.FieldByName('nomanut').AsString);
          LObj.AddPair('placa', LQry.FieldByName('placa').AsString);
          LObj.AddPair('data', LQry.FieldByName('data').AsString);
          LObj.AddPair('dataini', LQry.FieldByName('dataini').AsString);
          LObj.AddPair('datafin', LQry.FieldByName('datafin').AsString);
          LObj.AddPair('situacao', LQry.FieldByName('situacao').AsString);
          LArr.AddElement(LObj);
          LQry.Next;
        end;
        Res.Send<TJSONArray>(LArr);
      finally
        LQry.Free;
      end;
    end);

  // FROTA: listar manuten??es agendadas
  THorse.Get('/frota/listarManutAgend',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LConn: TFDConnection;
      LQry: TFDQuery;
      LArr: TJSONArray;
      LObj: TJSONObject;
    begin
      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;
      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text := 'select nomanutagend, placa, dataini, datafin, situacao from tabmanutagend order by nomanutagend desc';
        LQry.Open;
        LArr := TJSONArray.Create;
        while not LQry.Eof do
        begin
          LObj := TJSONObject.Create;
          LObj.AddPair('nomanutagend', LQry.FieldByName('nomanutagend').AsString);
          LObj.AddPair('placa', LQry.FieldByName('placa').AsString);
          LObj.AddPair('dataini', LQry.FieldByName('dataini').AsString);
          LObj.AddPair('datafin', LQry.FieldByName('datafin').AsString);
          LObj.AddPair('situacao', LQry.FieldByName('situacao').AsString);
          LArr.AddElement(LObj);
          LQry.Next;
        end;
        Res.Send<TJSONArray>(LArr);
      finally
        LQry.Free;
      end;
    end);

  // FROTA: listar manuten??o pneu (?ltimas 200)
  THorse.Get('/frota/listarManutPneu',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LConn: TFDConnection;
      LQry: TFDQuery;
      LArr: TJSONArray;
      LObj: TJSONObject;
    begin
      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;
      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text := 'select first 200 nomanutpneu, placa, nopneu, dataalt, calibragem from tabmanut_pneu order by nomanutpneu desc';
        LQry.Open;
        LArr := TJSONArray.Create;
        while not LQry.Eof do
        begin
          LObj := TJSONObject.Create;
          LObj.AddPair('nomanutpneu', LQry.FieldByName('nomanutpneu').AsString);
          LObj.AddPair('placa', LQry.FieldByName('placa').AsString);
          LObj.AddPair('nopneu', LQry.FieldByName('nopneu').AsString);
          LObj.AddPair('dataalt', LQry.FieldByName('dataalt').AsString);
          LObj.AddPair('calibragem', LQry.FieldByName('calibragem').AsString);
          LArr.AddElement(LObj);
          LQry.Next;
        end;
        Res.Send<TJSONArray>(LArr);
      finally
        LQry.Free;
      end;
    end);

  // FROTA: listar manuten??o preventiva
  THorse.Get('/frota/listarManutPrev',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LConn: TFDConnection;
      LQry: TFDQuery;
      LArr: TJSONArray;
      LObj: TJSONObject;
    begin
      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;
      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text := 'select first 200 nomanutprev, placa, data, situacao from tabmanutprev order by nomanutprev desc';
        LQry.Open;
        LArr := TJSONArray.Create;
        while not LQry.Eof do
        begin
          LObj := TJSONObject.Create;
          LObj.AddPair('nomanutprev', LQry.FieldByName('nomanutprev').AsString);
          LObj.AddPair('placa', LQry.FieldByName('placa').AsString);
          LObj.AddPair('data', LQry.FieldByName('data').AsString);
          LObj.AddPair('situacao', LQry.FieldByName('situacao').AsString);
          LArr.AddElement(LObj);
          LQry.Next;
        end;
        Res.Send<TJSONArray>(LArr);
      finally
        LQry.Free;
      end;
    end);

  // FROTA: listar solicita??o de manuten??o
  // FROTA: listar solicitacao de manutencao
  THorse.Get('/frota/listarSolicManut',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LConn: TFDConnection;
      LQry: TFDQuery;
      LArr: TJSONArray;
      LObj: TJSONObject;
    begin
      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;
      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text :=
          'SELECT FIRST 200 ' +
          '  S.NOSOLICMANUT, ' +
          '  S.DATAREG, ' +
          '  S.DATAALT, ' +
          '  S.PLACA, ' +
          '  S.DESCRICAO, ' +
          '  S.RISCO, ' +
          '  S.CPFMOT, ' +
          '  S.NOMOT, ' +
          '  M.NOMCLI AS NOMMOT, ' +
          '  S.CODIGOTRANSACAO, ' +
          '  S.DATAEMI, ' +
          '  COALESCE(S.APP_SITUACAO, 0) AS APP_SITUACAO ' +
          'FROM TABSOLICMANUT S ' +
          'LEFT JOIN TABCLI M ON M.NOCLI = S.NOMOT ' +
          'WHERE S.NOSOLICMANUT > 0 ' +
          'ORDER BY S.NOSOLICMANUT DESC';


        LQry.Open;
        LArr := TJSONArray.Create;
        while not LQry.Eof do
        begin
          LObj := TJSONObject.Create;
          LObj.AddPair('nosolicmanut', LQry.FieldByName('nosolicmanut').AsString);
          LObj.AddPair('datareg', LQry.FieldByName('datareg').AsString);
          LObj.AddPair('dataalt', LQry.FieldByName('dataalt').AsString);
          LObj.AddPair('placa', LQry.FieldByName('placa').AsString);
          LObj.AddPair('descricao', LQry.FieldByName('descricao').AsString);
          LObj.AddPair('risco', LQry.FieldByName('risco').AsString);
          LObj.AddPair('cpfmot', LQry.FieldByName('cpfmot').AsString);
          LObj.AddPair('nomot', LQry.FieldByName('nomot').AsString);
          LObj.AddPair('nommot', LQry.FieldByName('nommot').AsString);
          LObj.AddPair('codigotransacao', LQry.FieldByName('codigotransacao').AsString);
          LObj.AddPair('dataemi', LQry.FieldByName('dataemi').AsString);
          LObj.AddPair('app_situacao', LQry.FieldByName('app_situacao').AsString);
          LArr.AddElement(LObj);
          LQry.Next;
        end;
        Res.Send<TJSONArray>(LArr);
      finally
        LQry.Free;
      end;
    end);
  // FROTA: listar imagens da solicita??o
  THorse.Post('/frota/listarSolicManutImagens',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LJson: TJSONObject;
      LNoSol: string;
      LConn: TFDConnection;
      LQry: TFDQuery;
      LArr: TJSONArray;
      LObj: TJSONObject;
    begin
      LJson := Req.Body<TJSONObject>;
      LNoSol := '';
      if LJson <> nil then
        LNoSol := LJson.GetValue<string>('nosolmanut', '');

      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;

      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text := 'select nosolmanutimg, nosolmanut, caminho, nomearquivo from tabsolmanut_img';
        if LNoSol <> '' then
        begin
          LQry.SQL.Add('where nosolmanut = :nosol');
          LQry.ParamByName('nosol').AsString := LNoSol;
        end;
        LQry.Open;

        LArr := TJSONArray.Create;
        while not LQry.Eof do
        begin
          LObj := TJSONObject.Create;
          LObj.AddPair('nosolmanutimg', LQry.FieldByName('nosolmanutimg').AsString);
          LObj.AddPair('nosolmanut', LQry.FieldByName('nosolmanut').AsString);
          LObj.AddPair('caminho', LQry.FieldByName('caminho').AsString);
          LObj.AddPair('nomearquivo', LQry.FieldByName('nomearquivo').AsString);
          LArr.AddElement(LObj);
          LQry.Next;
        end;
        Res.Send<TJSONArray>(LArr);
      finally
        LQry.Free;
      end;
    end);

  // FROTA: inserir manuten??o preventiva
  THorse.Post('/frota/inserirManutPrev',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LJson: TJSONObject;
      LPlaca, LData, LSituacao: string;
      LConn: TFDConnection;
      LQry: TFDQuery;
      LId: Integer;
      LRes: TJSONObject;
    begin
      LJson := Req.Body<TJSONObject>;
      if LJson = nil then
      begin
        Res.Status(400).Send('Corpo JSON inv?lido');
        Exit;
      end;
      LPlaca := LJson.GetValue<string>('placa', '');
      LData := LJson.GetValue<string>('data', '');
      LSituacao := LJson.GetValue<string>('situacao', '');

      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;

      LId := NextId('select COALESCE(MAX(nomanutprev),0)+1 as id from tabmanutprev', LConn, 'id');

      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text := 'insert into tabmanutprev (nomanutprev, placa, data, situacao) values (:id, :placa, :data, :situacao) returning nomanutprev, placa, data, situacao';
        LQry.ParamByName('id').AsInteger := LId;
        LQry.ParamByName('placa').AsString := LPlaca;
        LQry.ParamByName('data').AsString := LData;
        LQry.ParamByName('situacao').AsString := LSituacao;
        LQry.Open;
        LRes := TJSONObject.Create;
        LRes.AddPair('nomanutprev', LQry.FieldByName('nomanutprev').AsString);
        LRes.AddPair('placa', LQry.FieldByName('placa').AsString);
        LRes.AddPair('data', LQry.FieldByName('data').AsString);
        LRes.AddPair('situacao', LQry.FieldByName('situacao').AsString);
        Res.Send<TJSONObject>(LRes);
      finally
        LQry.Free;
      end;
    end);

  // FROTA: inserir item de manuten??o preventiva
  THorse.Post('/frota/inserirManutPrevItem',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LJson: TJSONObject;
      LIdPrev, LDescricao: string;
      LConn: TFDConnection;
      LQry: TFDQuery;
      LId: Integer;
      LRes: TJSONObject;
    begin
      LJson := Req.Body<TJSONObject>;
      if LJson = nil then
      begin
        Res.Status(400).Send('Corpo JSON inv?lido');
        Exit;
      end;
      LIdPrev := LJson.GetValue<string>('nomanutprev', '');
      LDescricao := LJson.GetValue<string>('descricao', '');
      if LIdPrev = '' then
      begin
        Res.Status(400).Send('nomanutprev ? obrigat?rio');
        Exit;
      end;

      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;

      LId := NextId('select COALESCE(MAX(nomanutprevitem),0)+1 as id from tabmanutprevitem', LConn, 'id');

      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text := 'insert into tabmanutprevitem (nomanutprevitem, nomanutprev, descricao) values (:id, :prev, :descricao) returning nomanutprevitem, nomanutprev, descricao';
        LQry.ParamByName('id').AsInteger := LId;
        LQry.ParamByName('prev').AsString := LIdPrev;
        LQry.ParamByName('descricao').AsString := LDescricao;
        LQry.Open;
        LRes := TJSONObject.Create;
        LRes.AddPair('nomanutprevitem', LQry.FieldByName('nomanutprevitem').AsString);
        LRes.AddPair('nomanutprev', LQry.FieldByName('nomanutprev').AsString);
        LRes.AddPair('descricao', LQry.FieldByName('descricao').AsString);
        Res.Send<TJSONObject>(LRes);
      finally
        LQry.Free;
      end;
    end);

  // FROTA: update manuten??o preventiva
  THorse.Post('/frota/updateManutPrev',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LJson: TJSONObject;
      LId, LPlaca, LData, LSituacao: string;
      LConn: TFDConnection;
      LQry: TFDQuery;
      LRes: TJSONObject;
    begin
      LJson := Req.Body<TJSONObject>;
      if LJson = nil then
      begin
        Res.Status(400).Send('Corpo JSON inv?lido');
        Exit;
      end;
      LId := LJson.GetValue<string>('nomanutprev', '');
      if LId = '' then
      begin
        Res.Status(400).Send('nomanutprev ? obrigat?rio');
        Exit;
      end;
      LPlaca := LJson.GetValue<string>('placa', '');
      LData := LJson.GetValue<string>('data', '');
      LSituacao := LJson.GetValue<string>('situacao', '');

      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;

      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text := 'update tabmanutprev set placa = :placa, data = :data, situacao = :situacao where nomanutprev = :id returning nomanutprev, placa, data, situacao';
        LQry.ParamByName('placa').AsString := LPlaca;
        LQry.ParamByName('data').AsString := LData;
        LQry.ParamByName('situacao').AsString := LSituacao;
        LQry.ParamByName('id').AsString := LId;
        LQry.Open;
        LRes := TJSONObject.Create;
        if not LQry.Eof then
        begin
          LRes.AddPair('nomanutprev', LQry.FieldByName('nomanutprev').AsString);
          LRes.AddPair('placa', LQry.FieldByName('placa').AsString);
          LRes.AddPair('data', LQry.FieldByName('data').AsString);
          LRes.AddPair('situacao', LQry.FieldByName('situacao').AsString);
        end;
        Res.Send<TJSONObject>(LRes);
      finally
        LQry.Free;
      end;
    end);

  // FROTA: update item manuten??o preventiva
  THorse.Post('/frota/updateManutPrevItem',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LJson: TJSONObject;
      LId, LDescricao: string;
      LConn: TFDConnection;
      LQry: TFDQuery;
      LRes: TJSONObject;
    begin
      LJson := Req.Body<TJSONObject>;
      if LJson = nil then
      begin
        Res.Status(400).Send('Corpo JSON inv?lido');
        Exit;
      end;
      LId := LJson.GetValue<string>('nomanutprevitem', '');
      LDescricao := LJson.GetValue<string>('descricao', '');
      if LId = '' then
      begin
        Res.Status(400).Send('nomanutprevitem ? obrigat?rio');
        Exit;
      end;

      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;

      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text := 'update tabmanutprevitem set descricao = :descricao where nomanutprevitem = :id returning nomanutprevitem, nomanutprev, descricao';
        LQry.ParamByName('descricao').AsString := LDescricao;
        LQry.ParamByName('id').AsString := LId;
        LQry.Open;
        LRes := TJSONObject.Create;
        if not LQry.Eof then
        begin
          LRes.AddPair('nomanutprevitem', LQry.FieldByName('nomanutprevitem').AsString);
          LRes.AddPair('nomanutprev', LQry.FieldByName('nomanutprev').AsString);
          LRes.AddPair('descricao', LQry.FieldByName('descricao').AsString);
        end;
        Res.Send<TJSONObject>(LRes);
      finally
        LQry.Free;
      end;
    end);

  // FROTA: inserir solicita??o de manuten??o
  THorse.Post('/frota/inserirSolicManut',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LJson: TJSONObject;
      LPlaca, LDescr, LSituacao: string;
      LConn: TFDConnection;
      LQry: TFDQuery;
      LId: Integer;
      LRes: TJSONObject;
    begin
      LJson := Req.Body<TJSONObject>;
      if LJson = nil then
      begin
        Res.Status(400).Send('Corpo JSON inv?lido');
        Exit;
      end;
      LPlaca := LJson.GetValue<string>('placa', '');
      LDescr := LJson.GetValue<string>('descr_probl', '');
      LSituacao := LJson.GetValue<string>('situacao', 'P'); // pendente

      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;

      LId := NextId('select COALESCE(MAX(nosolmanut),0)+1 as id from tabsolmanut', LConn, 'id');

      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text := 'insert into tabsolmanut (nosolmanut, placa, datasol, descr_probl, situacao) values (:id, :placa, :datasol, :descr, :situacao) returning nosolmanut, placa, datasol, descr_probl, situacao';
        LQry.ParamByName('id').AsInteger := LId;
        LQry.ParamByName('placa').AsString := LPlaca;
        LQry.ParamByName('datasol').AsString := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
        LQry.ParamByName('descr').AsString := LDescr;
        LQry.ParamByName('situacao').AsString := LSituacao;
        LQry.Open;
        LRes := TJSONObject.Create;
        LRes.AddPair('nosolmanut', LQry.FieldByName('nosolmanut').AsString);
        LRes.AddPair('placa', LQry.FieldByName('placa').AsString);
        LRes.AddPair('datasol', LQry.FieldByName('datasol').AsString);
        LRes.AddPair('descr_probl', LQry.FieldByName('descr_probl').AsString);
        LRes.AddPair('situacao', LQry.FieldByName('situacao').AsString);
        Res.Send<TJSONObject>(LRes);
      finally
        LQry.Free;
      end;
    end);

  // FROTA: inserir imagens de solicita??o
  THorse.Post('/frota/inserirSolicManutImagens',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LJson: TJSONObject;
      LNoSol, LCaminho, LNome: string;
      LConn: TFDConnection;
      LQry: TFDQuery;
      LId: Integer;
      LRes: TJSONObject;
    begin
      LJson := Req.Body<TJSONObject>;
      if LJson = nil then
      begin
        Res.Status(400).Send('Corpo JSON inv?lido');
        Exit;
      end;
      LNoSol := LJson.GetValue<string>('nosolmanut', '');
      LCaminho := LJson.GetValue<string>('caminho', '');
      LNome := LJson.GetValue<string>('nomearquivo', '');
      if (LNoSol = '') or (LCaminho = '') or (LNome = '') then
      begin
        Res.Status(400).Send('Campos obrigat?rios: nosolmanut, caminho, nomearquivo');
        Exit;
      end;

      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;

      LId := NextId('select COALESCE(MAX(nosolmanutimg),0)+1 as id from tabsolmanut_img', LConn, 'id');

      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text := 'insert into tabsolmanut_img (nosolmanutimg, nosolmanut, caminho, nomearquivo) values (:id, :nosol, :caminho, :nome) returning nosolmanutimg, nosolmanut, caminho, nomearquivo';
        LQry.ParamByName('id').AsInteger := LId;
        LQry.ParamByName('nosol').AsString := LNoSol;
        LQry.ParamByName('caminho').AsString := LCaminho;
        LQry.ParamByName('nome').AsString := LNome;
        LQry.Open;
        LRes := TJSONObject.Create;
        LRes.AddPair('nosolmanutimg', LQry.FieldByName('nosolmanutimg').AsString);
        LRes.AddPair('nosolmanut', LQry.FieldByName('nosolmanut').AsString);
        LRes.AddPair('caminho', LQry.FieldByName('caminho').AsString);
        LRes.AddPair('nomearquivo', LQry.FieldByName('nomearquivo').AsString);
        Res.Send<TJSONObject>(LRes);
      finally
        LQry.Free;
      end;
    end);

  // FROTA: inserir manuten??o pneu simples (ajuste de calibragem e sulco)
  THorse.Post('/frota/inserirManutPneu',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LJson: TJSONObject;
      LNopneu, LCalibragem, LKm, LPlaca, LUsuario: string;
      LValor, LValor2, LValor3, LValor4: string;
      LConn: TFDConnection;
      LQry: TFDQuery;
      LId: Integer;
      LRes: TJSONObject;
    begin
      LJson := Req.Body<TJSONObject>;
      if LJson = nil then
      begin
        Res.Status(400).Send('Corpo JSON inv?lido');
        Exit;
      end;
      LNopneu := LJson.GetValue<string>('nopneu', '');
      LCalibragem := LJson.GetValue<string>('calibragem', '');
      LKm := LJson.GetValue<string>('km', '');
      LPlaca := LJson.GetValue<string>('placa', '');
      LUsuario := LJson.GetValue<string>('usuario', '');
      LValor := LJson.GetValue<string>('valor', '');
      LValor2 := LJson.GetValue<string>('valor2', '');
      LValor3 := LJson.GetValue<string>('valor3', '');
      LValor4 := LJson.GetValue<string>('valor4', '');

      if (LNopneu = '') or (LCalibragem = '') or (LUsuario = '') or (LValor = '') or (LValor2 = '') or (LValor3 = '') or (LValor4 = '') then
      begin
        Res.Status(400).Send('Campos obrigat?rios: nopneu, calibragem, usuario, valor, valor2, valor3, valor4');
        Exit;
      end;

      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;

      LId := NextId('select COALESCE(MAX(nomanutpneu),0)+1 as id from tabmanut_pneu', LConn, 'id');

      // cria registro em tabmanut_pneu
      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text :=
          'insert into tabmanut_pneu (nomanutpneu, dataalt, datareg, usuario, calibragem, placa, km, nopneu) ' +
          'values (:id, :dataalt, :datareg, :usuario, :calibragem, :placa, :km, :nopneu) ' +
          'returning nomanutpneu';
        LQry.ParamByName('id').AsInteger := LId;
        LQry.ParamByName('dataalt').AsString := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
        LQry.ParamByName('datareg').AsString := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
        LQry.ParamByName('usuario').AsString := LUsuario;
        LQry.ParamByName('calibragem').AsString := LCalibragem;
        if LPlaca <> '' then LQry.ParamByName('placa').AsString := LPlaca else LQry.ParamByName('placa').Clear;
        if LKm <> '' then LQry.ParamByName('km').AsString := LKm else LQry.ParamByName('km').Clear;
        LQry.ParamByName('nopneu').AsString := LNopneu;
        LQry.Open;
      finally
        LQry.Free;
      end;

      // cria sulco
      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text :=
          'insert into tabpneu_sulco (nopneusulco, datareg, dataalt, usuario, nopneu, placa, km, valor, valor2, valor3, valor4, nomanutpneu) ' +
          'values ((select COALESCE(MAX(nopneusulco),0)+1 from tabpneu_sulco), :datareg, :dataalt, :usuario, :nopneu, :placa, :km, :v1, :v2, :v3, :v4, :manut) ' +
          'returning nopneusulco';
        LQry.ParamByName('datareg').AsString := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
        LQry.ParamByName('dataalt').AsString := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
        LQry.ParamByName('usuario').AsString := LUsuario;
        LQry.ParamByName('nopneu').AsString := LNopneu;
        if LPlaca <> '' then LQry.ParamByName('placa').AsString := LPlaca else LQry.ParamByName('placa').Clear;
        if LKm <> '' then LQry.ParamByName('km').AsString := LKm else LQry.ParamByName('km').Clear;
        LQry.ParamByName('v1').AsString := LValor;
        LQry.ParamByName('v2').AsString := LValor2;
        LQry.ParamByName('v3').AsString := LValor3;
        LQry.ParamByName('v4').AsString := LValor4;
        LQry.ParamByName('manut').AsInteger := LId;
        LQry.Open;
      finally
        LQry.Free;
      end;

      // cria calibragem
      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text :=
          'insert into tabpneu_calibragem (nopneucalibragem, datareg, dataalt, nopneu, valor, km, placa, usuario, nomanutpneu) ' +
          'values ((select COALESCE(MAX(nopneucalibragem),0)+1 from tabpneu_calibragem), :datareg, :dataalt, :nopneu, :valor, :km, :placa, :usuario, :manut) ' +
          'returning nopneucalibragem, valor, km, nomanutpneu';
        LQry.ParamByName('datareg').AsString := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
        LQry.ParamByName('dataalt').AsString := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
        LQry.ParamByName('nopneu').AsString := LNopneu;
        LQry.ParamByName('valor').AsString := LCalibragem;
        if LKm <> '' then LQry.ParamByName('km').AsString := LKm else LQry.ParamByName('km').Clear;
        if LPlaca <> '' then LQry.ParamByName('placa').AsString := LPlaca else LQry.ParamByName('placa').Clear;
        LQry.ParamByName('usuario').AsString := LUsuario;
        LQry.ParamByName('manut').AsInteger := LId;
        LQry.Open;
      finally
        LQry.Free;
      end;

      LRes := TJSONObject.Create;
      LRes.AddPair('nomanutpneu', TJSONNumber.Create(LId));
      Res.Send<TJSONObject>(LRes);
    end);

  // FROTA: inserir lista de manuten??es pneu (simplificada)
  THorse.Post('/frota/inserirManutPneuLista',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      LJson: TJSONObject;
      LArr: TJSONArray;
      I: Integer;
      LItem: TJSONObject;
      LResults: TJSONArray;
      LNopneu, LCalibragem, LKm, LPlaca, LUsuario: string;
      LValor, LValor2, LValor3, LValor4: string;
      LConn: TFDConnection;
      LId: Integer;
      Q: TFDQuery;
    begin
      LJson := Req.Body<TJSONObject>;
      if (LJson = nil) or (not (LJson.TryGetValue<TJSONArray>('pneus_manut', LArr))) then
      begin
        Res.Status(400).Send('Campo pneus_manut obrigat?rio (array)');
        Exit;
      end;

      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;

      LResults := TJSONArray.Create;
      for I := 0 to LArr.Count - 1 do
      begin
        if LArr.Items[I] is TJSONObject then
        begin
          LItem := TJSONObject(LArr.Items[I]);
          LNopneu := LItem.GetValue<string>('nopneu', '');
          LCalibragem := LItem.GetValue<string>('calibragem', '');
          LKm := LItem.GetValue<string>('km', '');
          LPlaca := LItem.GetValue<string>('placa', '');
          LUsuario := LItem.GetValue<string>('usuario', '');
          LValor := LItem.GetValue<string>('valor', '');
          LValor2 := LItem.GetValue<string>('valor2', '');
          LValor3 := LItem.GetValue<string>('valor3', '');
          LValor4 := LItem.GetValue<string>('valor4', '');

          if (LNopneu = '') or (LCalibragem = '') or (LUsuario = '') or (LValor = '') or (LValor2 = '') or (LValor3 = '') or (LValor4 = '') then
            Continue;

          LId := NextId('select COALESCE(MAX(nomanutpneu),0)+1 as id from tabmanut_pneu', LConn, 'id');

          // manut_pneu
          Q := TFDQuery.Create(nil);
          try
            Q.Connection := LConn;
            Q.SQL.Text :=
              'insert into tabmanut_pneu (nomanutpneu, dataalt, datareg, usuario, calibragem, placa, km, nopneu, cpfmot, app_situacao) ' +
              'values (:id, :dataalt, :datareg, :usuario, :calibragem, :placa, :km, :nopneu, :cpfmot, 0) ' +
              'returning nomanutpneu';
            Q.ParamByName('id').AsInteger := LId;
            Q.ParamByName('dataalt').AsString := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
            Q.ParamByName('datareg').AsString := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
            Q.ParamByName('usuario').AsString := LUsuario;
            Q.ParamByName('calibragem').AsString := LCalibragem;
            if LPlaca <> '' then Q.ParamByName('placa').AsString := LPlaca else Q.ParamByName('placa').Clear;
            if LKm <> '' then Q.ParamByName('km').AsString := LKm else Q.ParamByName('km').Clear;
            Q.ParamByName('nopneu').AsString := LNopneu;
            Q.ParamByName('cpfmot').Clear;
            Q.Open;
          finally
            Q.Free;
          end;

          // sulco
          Q := TFDQuery.Create(nil);
          try
            Q.Connection := LConn;
            Q.SQL.Text :=
              'insert into tabpneu_sulco (nopneusulco, datareg, dataalt, usuario, nopneu, placa, km, valor, valor2, valor3, valor4, nomanutpneu) ' +
              'values ((select COALESCE(MAX(nopneusulco),0)+1 from tabpneu_sulco), :datareg, :dataalt, :usuario, :nopneu, :placa, :km, :v1, :v2, :v3, :v4, :manut) ' +
              'returning nopneusulco';
            Q.ParamByName('datareg').AsString := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
            Q.ParamByName('dataalt').AsString := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
            Q.ParamByName('usuario').AsString := LUsuario;
            Q.ParamByName('nopneu').AsString := LNopneu;
            if LPlaca <> '' then Q.ParamByName('placa').AsString := LPlaca else Q.ParamByName('placa').Clear;
            if LKm <> '' then Q.ParamByName('km').AsString := LKm else Q.ParamByName('km').Clear;
            Q.ParamByName('v1').AsString := LValor;
            Q.ParamByName('v2').AsString := LValor2;
            Q.ParamByName('v3').AsString := LValor3;
            Q.ParamByName('v4').AsString := LValor4;
            Q.ParamByName('manut').AsInteger := LId;
            Q.Open;
          finally
            Q.Free;
          end;

          // calibragem
          Q := TFDQuery.Create(nil);
          try
            Q.Connection := LConn;
            Q.SQL.Text :=
              'insert into tabpneu_calibragem (nopneucalibragem, datareg, dataalt, nopneu, valor, km, placa, usuario, nomanutpneu) ' +
              'values ((select COALESCE(MAX(nopneucalibragem),0)+1 from tabpneu_calibragem), :datareg, :dataalt, :nopneu, :valor, :km, :placa, :usuario, :manut) ' +
              'returning nopneucalibragem';
            Q.ParamByName('datareg').AsString := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
            Q.ParamByName('dataalt').AsString := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
            Q.ParamByName('nopneu').AsString := LNopneu;
            Q.ParamByName('valor').AsString := LCalibragem;
            if LKm <> '' then Q.ParamByName('km').AsString := LKm else Q.ParamByName('km').Clear;
            if LPlaca <> '' then Q.ParamByName('placa').AsString := LPlaca else Q.ParamByName('placa').Clear;
            Q.ParamByName('usuario').AsString := LUsuario;
            Q.ParamByName('manut').AsInteger := LId;
            Q.Open;
          finally
            Q.Free;
          end;

          LResults.AddElement(TJSONObject.Create(TJSONPair.Create('nomanutpneu', TJSONNumber.Create(LId))));
        end;
      end;
      Res.Send<TJSONArray>(LResults);
    end);

  // FROTA: inserir manuten??o (tabela tabmanut)
  THorse.Post('/frota/inserirManut',
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      J: TJSONObject;
      LConn: TFDConnection;
      LQry: TFDQuery;
      LId: Integer;
      LRes: TJSONObject;
    begin
      J := Req.Body<TJSONObject>;
      if J = nil then
      begin
        Res.Status(400).Send('Corpo JSON inv?lido');
        Exit;
      end;

      LConn := dtmConnec.FDConnection;
      if not LConn.Connected then
        LConn.Open;

      LId := NextId('select COALESCE(MAX(nomanut),0)+1 as id from tabmanut', LConn, 'id');

      LQry := TFDQuery.Create(nil);
      try
        LQry.Connection := LConn;
        LQry.SQL.Text :=
          'insert into tabmanut (nomanut, data, dataini, placa, km, solicitante, descr_probl, descr_exec, causa_manut, datafin, resp_manut, totalpecas, totalmo, totalgeral, usuario, noemp, nonf, dataserv, placacavvinc, nomot, imagem, nopg, noparc, datavcto_prev, isentarpgto, notipmanut, situacao, noop, req_estoque, chavenfe, totaldesc, xml, nonf_mo, noordcompra, noordserv, gen_docs, obs, nomanutagend) ' +
          'values (:id, :data, :dataini, :placa, :km, :solicitante, :descr_probl, :descr_exec, :causa_manut, :datafin, :resp_manut, :totalpecas, :totalmo, :totalgeral, :usuario, :noemp, :nonf, :dataserv, :placacavvinc, :nomot, :imagem, :nopg, :noparc, :datavcto_prev, :isentarpgto, :notipmanut, :situacao, :noop, :req_estoque, :chavenfe, :totaldesc, :xml, :nonf_mo, :noordcompra, :noordserv, :gen_docs, :obs, :nomanutagend) ' +
          'returning nomanut';
        LQry.ParamByName('id').AsInteger := LId;
        LQry.ParamByName('data').AsString := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now);
        LQry.ParamByName('dataini').AsString := J.GetValue<string>('dataini', '');
        LQry.ParamByName('placa').AsString := J.GetValue<string>('placa', '');
        LQry.ParamByName('km').AsString := J.GetValue<string>('km', '');
        LQry.ParamByName('solicitante').AsString := J.GetValue<string>('solicitante', '');
        LQry.ParamByName('descr_probl').AsString := J.GetValue<string>('descr_probl', '');
        LQry.ParamByName('descr_exec').AsString := J.GetValue<string>('descr_exec', '');
        LQry.ParamByName('causa_manut').AsString := J.GetValue<string>('causa_manut', '');
        LQry.ParamByName('datafin').AsString := J.GetValue<string>('datafin', '');
        LQry.ParamByName('resp_manut').AsString := J.GetValue<string>('resp_manut', '');
        LQry.ParamByName('totalpecas').AsString := J.GetValue<string>('totalpecas', '');
        LQry.ParamByName('totalmo').AsString := J.GetValue<string>('totalmo', '');
        LQry.ParamByName('totalgeral').AsString := J.GetValue<string>('totalgeral', '');
        LQry.ParamByName('usuario').AsString := J.GetValue<string>('usuario', '');
        LQry.ParamByName('noemp').AsString := J.GetValue<string>('noemp', '');
        LQry.ParamByName('nonf').AsString := J.GetValue<string>('nonf', '');
        LQry.ParamByName('dataserv').AsString := J.GetValue<string>('dataserv', '');
        LQry.ParamByName('placacavvinc').AsString := J.GetValue<string>('placacavvinc', '');
        LQry.ParamByName('nomot').AsString := J.GetValue<string>('nomot', '');
        LQry.ParamByName('imagem').AsString := J.GetValue<string>('imagem', '');
        LQry.ParamByName('nopg').AsString := J.GetValue<string>('nopg', '');
        LQry.ParamByName('noparc').AsString := J.GetValue<string>('noparc', '');
        LQry.ParamByName('datavcto_prev').AsString := J.GetValue<string>('datavcto_prev', '');
        LQry.ParamByName('isentarpgto').AsString := J.GetValue<string>('isentarpgto', '');
        LQry.ParamByName('notipmanut').AsString := J.GetValue<string>('notipmanut', '');
        LQry.ParamByName('situacao').AsString := J.GetValue<string>('situacao', '');
        LQry.ParamByName('noop').AsString := J.GetValue<string>('noop', '');
        LQry.ParamByName('req_estoque').AsString := J.GetValue<string>('req_estoque', '');
        LQry.ParamByName('chavenfe').AsString := J.GetValue<string>('chavenfe', '');
        LQry.ParamByName('totaldesc').AsString := J.GetValue<string>('totaldesc', '');
        LQry.ParamByName('xml').AsString := J.GetValue<string>('xml', '');
        LQry.ParamByName('nonf_mo').AsString := J.GetValue<string>('nonf_mo', '');
        LQry.ParamByName('noordcompra').AsString := J.GetValue<string>('noordcompra', '');
        LQry.ParamByName('noordserv').AsString := J.GetValue<string>('noordserv', '');
        LQry.ParamByName('gen_docs').AsString := J.GetValue<string>('gen_docs', '');
        LQry.ParamByName('obs').AsString := J.GetValue<string>('obs', '');
        LQry.ParamByName('nomanutagend').AsString := J.GetValue<string>('nomanutagend', '');
        LQry.Open;
        LRes := TJSONObject.Create;
        LRes.AddPair('nomanut', LQry.FieldByName('nomanut').AsString);
        Res.Send<TJSONObject>(LRes);
      finally
        LQry.Free;
      end;
    end);
end;

end.
