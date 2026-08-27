# Go binding

```go
package main

import (
    "fmt"
    "log"

    veiltext "your/module/path" // copy bindings/go into your module
)

func main() {
    c := veiltext.New("http://127.0.0.1:7478")
    enc, err := c.Encrypt("hello", []veiltext.Step{{Type: "base64"}})
    if err != nil { log.Fatal(err) }
    fmt.Println(enc.Ciphertext)
}
```

Copy `bindings/go/veiltext.go` into your module, or vendor it.
