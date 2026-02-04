program SiservAPI;

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  Horse,
  Horse.Jhonson,
  Horse.CORS,
  URoutes in 'URoutes.pas',
  DMConnec in 'DMConnec.pas' {dtmConnec: TDataModule},
  uutil_rotinas in 'uutil_rotinas.pas';

begin
  ReportMemoryLeaksOnShutdown := True;

  try
    dtmConnec := TdtmConnec.Create(nil);

    THorse.Use(Cors);
    THorse.Use(Jhonson);

    RegisterRoutes;

    THorse.Listen(9000,
      procedure
      begin
        Writeln('Siserv API ativa em http://localhost:9000');
        Writeln('Pressione Ctrl+C para encerrar.');
      end);
  except
    on E: Exception do
    begin
      Writeln('Erro ao iniciar servidor: ' + E.Message);
      Halt(1);
    end;
  end;
end.
