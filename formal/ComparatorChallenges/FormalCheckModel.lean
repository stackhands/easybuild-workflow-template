-- formal/check.zig leanPin, leanAccepted and tlcAccepted.

def pinAccepted (version : String) : Bool :=
  version == "4.34.1"

def startsWith : List Char → List Char → Bool
  | _, [] => true
  | [], _ => false
  | h :: hs, n :: ns => h == n && startsWith hs ns

def containsMark : List Char → List Char → Bool
  | [], needle => needle.isEmpty
  | haystack@(_ :: hs), needle => startsWith haystack needle || containsMark hs needle

def pinMark : List Char := "version 4.34.1,".toList

def linePinAccepted (version : List Char) : Bool :=
  containsMark version pinMark

def brokenLeanAccepted (exitedZero : Bool) (saysFalse : Bool) : Bool :=
  !exitedZero && saysFalse

def brokenTlcAccepted (exitedZero : Bool) (namesInvariant : Bool) : Bool :=
  !exitedZero && namesInvariant
