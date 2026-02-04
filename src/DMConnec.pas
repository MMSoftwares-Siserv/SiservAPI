unit DMConnec;

interface

uses
  SysUtils, Classes, DB, Forms, Controls, System.IniFiles,
  FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Error, FireDAC.UI.Intf,
  FireDAC.Phys.Intf, FireDAC.Stan.Def, FireDAC.Stan.Pool, FireDAC.Stan.Async,
  FireDAC.Phys, FireDAC.Phys.MySQL, FireDAC.VCLUI.Wait, FireDAC.Comp.UI,
  FireDAC.Comp.Client, FireDAC.Phys.IBBase, FireDAC.Phys.FB, FireDAC.Phys.PG,
  FireDAC.Comp.ScriptCommands, FireDAC.Stan.Util, FireDAC.Comp.Script,
  FireDAC.Phys.IB, FireDAC.Stan.Param, FireDAC.DatS, FireDAC.DApt.Intf,
  FireDAC.DApt, FireDAC.Comp.DataSet, FireDAC.Phys.FBDef, uutil_rotinas;

type
  TdtmConnec = class(TDataModule)
    FDConnection: TFDConnection;
    FDTransaction: TFDTransaction;
    FDGUIxWaitCursor: TFDGUIxWaitCursor;
    FDPhysFBDriverLink1: TFDPhysFBDriverLink;
    FDQuery: TFDQuery;
    FDConnRemoto: TFDConnection;
    FDQryRemoto: TFDQuery;
    FDTransRemoto: TFDTransaction;
    procedure DataModuleCreate(Sender: TObject);
  private
    { Private declarations }
    FDateLoaded             : TDateTime;
    FUsuario                : string;
    FServerDB               : string;
    FPathDB                 : string;
    FUserDB                 : string;
    FPassDB                 : string;
    FPassDBImagem           : string;
    FPortaDB                : string;
    FDialectDB              : Integer;
    FCharsetDB              : string;
    FRoleDB                 : string;
    FslTermosDesconsiderados: TStringList;

    function getUsuario: string;

    procedure setUserDB(const Value: string);
    procedure setServerDB(const Value: string);
    procedure setPathDB(const Value: string);
    procedure setPortaDB(const Value: string);
    procedure setDialectDB(const Value: Integer);
    procedure setRoleDB(const Value: string);
    procedure setCharsetDB(const Value: string);
    procedure setUsuario(const Value: string);
  public
    { Public declarations }
  end;

var
  dtmConnec: TdtmConnec;

implementation

{$R *.dfm}

procedure TdtmConnec.DataModuleCreate(Sender: TObject);
var
  LIniPath: string;
  Ini: TIniFile;
begin
  // Procura o arquivo de configuracao na pasta atual ou ao lado do executavel
  LIniPath := IncludeTrailingPathDelimiter(GetCurrentDir) + 'SISERVAPI.CONF';
  if not FileExists(LIniPath) then
    LIniPath := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + 'SISERVAPI.CONF';

  if not FileExists(LIniPath) then
    raise Exception.Create('Arquivo de configuracao SISERVAPI.CONF nao encontrado.');

  Ini := TIniFile.Create(LIniPath);
  try
    // Conexao principal (SERVIDOR)
    FDConnection.Params.Clear;
    FDConnection.Params.DriverID := 'FB';
    FDConnection.Params.Values['Protocol'] := 'TCPIP';
    FDConnection.Params.Values['Server'] := Ini.ReadString('SERVIDOR', 'IP', 'localhost');
    FDConnection.Params.Database := Ini.ReadString('SERVIDOR', 'Database', '');
    FDConnection.Params.UserName := Ini.ReadString('SERVIDOR', 'User', '');
    FDConnection.Params.Password := decrypt(Ini.ReadString('SERVIDOR', 'Password', ''));
    FDConnection.Params.Values['SQLDialect'] := Ini.ReadString('SERVIDOR', 'SQLDialect', '3');
    FDConnection.Params.Values['CharacterSet'] := Ini.ReadString('SERVIDOR', 'Charset', 'UTF8');
    FDConnection.Params.Values['RoleName'] := Ini.ReadString('SERVIDOR', 'Role', '');
    FDConnection.LoginPrompt := False;
  finally
    Ini.Free;
  end;
end;

function TdtmConnec.getUsuario: string;
begin
  Result := FUsuario;
end;

procedure TdtmConnec.setUsuario(const Value: string);
begin
  FUsuario := Value;
end;

procedure TdtmConnec.setUserDB(const Value: string);
begin
  FUserDB := Value;
  FPassDB := '';
end;

procedure TdtmConnec.setPathDB(const Value: string);
begin
  FPathDB := Value;
end;

procedure TdtmConnec.setPortaDB(const Value: string);
begin
  FPortaDB := Value;
end;

procedure TdtmConnec.setServerDB(const Value: string);
begin
  FServerDB := Value;
end;

procedure TdtmConnec.setDialectDB(const Value: Integer);
begin
  FDialectDB := Value;
end;

procedure TdtmConnec.setCharsetDB(const Value: string);
begin
  FCharsetDB := Value;
end;

procedure TdtmConnec.setRoleDB(const Value: string);
begin
  FRoleDB := Value;
end;

end.
