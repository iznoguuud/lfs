{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsTestChecks;

// The checks of the console test programs (LfsJsTest, LfsSocketTest): PASS / FAIL per check, the failures counted for
// the exit code

interface

var
  Failures: Integer = 0;

procedure Check(const Name: string; Ok: boolean; const Detail: string = '');

implementation

procedure Check(const Name: string; Ok: boolean; const Detail: string);
begin
  if Ok then
    Writeln('PASS  ', Name)
  else
    begin
      Writeln('FAIL  ', Name, ': ', Detail);
      Inc(Failures);
    end;
end;

end.
