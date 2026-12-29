-- zig/pyre.zig names_blob and lookupName.

def auditLimit : Nat := 1000000

def namesA : List Nat := [1, 2]
def namesB : List Nat := [3, 4]

def namesBlob (a b : List Nat) : List Nat := a ++ b

def sizeA : Nat := 529878
def sizeB : Nat := 529846
