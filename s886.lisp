; Express has a different UART start function, see the documentation for details
(if (eq (sysinfo 'hw-type) 'hw-express)
    (uart-start 1 20 21 9600)
    (uart-start 9600)
)

(define slow-speed 25)
(define medium-speed 35)
(define fast-speed 50)

(define uart-buf-rx (array-create 21))
(def throttle 0)
(def wheel-diameter 0)
(def speed-x10 0)
(def impulses 6000)
(def current-mode 0)
(def old-current-mode 0)
(def switch-times 0)
(def adc-detached 0)
(def temp-times 0)
(def temp-buffer 0.0)

; TX buffer for response
(define uart-buf-tx (array-create 14))

; Buffer for command 100 response (CAN)
(define can-buf-cmd100 (array-create 50))

; Function to initialize buffer with data
(defun init-buffer (buffer data)
    (looprange i 0 (length data)
        (bufset-u8 buffer i (ix data i))
    )
)

; Initialize TX buffer with fixed data
(init-buffer uart-buf-tx '(0x02 0x0E 0x01 0x00 0x80 0x00 0x00 0x00
                           0x00 0x50 0x00 0x00 0xFF 0x00)) ; Last byte (CRC) will be calculated

; CRC check function (analog of bool check_crc)
(defun check-crc () {
    ; Check if byte 0 is 1 and byte 1 is 20
    (if (and (= (bufget-u8 uart-buf-rx 0) 1)
             (= (bufget-u8 uart-buf-rx 1) 20)) {
        (let ((crc 0)) {
            ; Calculate XOR of all bytes except the last one
            (looprange i 0 19
                (setq crc (bitwise-xor crc (bufget-u8 uart-buf-rx i)))
            )
            ; Compare with the last byte (CRC)
            (= crc (bufget-u8 uart-buf-rx 19))
        })
    } {
        ; Return false if header bytes are incorrect
        nil
    })
})

; Function to calculate impulses based on speed and wheel diameter
(defun calculate-impulses () {
    (if (or (= speed-x10 0) (= wheel-diameter 0))
        (setq impulses 6000)  ; Default value when speed or diameter is 0
        (let ((circumference-m (* 3.14159 wheel-diameter 0.00254))  ; Convert inches to meters
              (speed-mps (/ speed-x10 36.0)))                       ; Convert km/h*10 to m/s
            (let ((rotations-per-second (/ speed-mps circumference-m))) {
                (if (= rotations-per-second 0)
                    (setq impulses 6000)  ; Fallback value
                    (setq impulses (to-i (/ 1000.0 rotations-per-second)))
                )
            })
        )
    )
})

; Function to send command 100 response via CAN
(defun send-cmd100-response-can (can-id) {
    (let ((text "First setting\n\nSecond setting\n\nThird setting")
          (text-len (str-len text))) {
        ; Copy text bytes to buffer (strings are byte arrays)
        (looprange i 0 text-len
            (bufset-u8 can-buf-cmd100 i (bufget-u8 text i))
        )
        ; Resize buffer to exact text length
        (buf-resize can-buf-cmd100 nil text-len)
        ; Send via CAN using canmsg-send (slot 0, or use can-send-sid for direct CAN frame)
        ; Using canmsg-send: send to the same can-id that sent the command, slot 0
        (canmsg-send can-id 0 can-buf-cmd100)
        (print (str-merge "Command 100 response sent via CAN to ID: " (to-str can-id)))
    })
})

; Function to calculate CRC and send TX buffer
(defun send-response (){
    ; Update impulses in TX buffer
    (let ((pulses impulses)) {
        ; If speed is 0, set pulses to 0x1770
        (if (= speed-x10 0)
            (setq pulses 0x1770)
        )
        ; Set pulses in TX buffer (big-endian: high byte first)
        (bufset-u8 uart-buf-tx 8 (shr pulses 8))   ; High byte
        (bufset-u8 uart-buf-tx 9 (bitwise-and pulses 0xFF))          ; Low byte
    })

    (let ((crc 0)) {
        ; Calculate XOR of first 13 bytes
        (looprange i 0 13
            (setq crc (bitwise-xor crc (bufget-u8 uart-buf-tx i)))
        )
        ; Set CRC as last byte
        (bufset-u8 uart-buf-tx 13 crc)
        ; Send the buffer
        (uart-write uart-buf-tx)
        ;(print (str-merge "Response sent with CRC: 0x" (str-from-n crc "%02X")))
    })
})

(defun play-stop () {
    (sleep 0.3)
    (foc-play-stop)
})

(defun read-thd ()
    (loopwhile t {
            (uart-read-bytes uart-buf-rx 20 0)
            ; Check if first byte is 1 and CRC is valid
            (if (check-crc)
                (progn
                    ; Extract throttle value from bytes 16 and 17 (little-endian)
                    (setq throttle (+ (bufget-u8 uart-buf-rx 17)
                                     (* (bufget-u8 uart-buf-rx 16) 256)))

                    (setq wheel-diameter (+ (bufget-u8 uart-buf-rx 8)
                                     (* (bufget-u8 uart-buf-rx 7) 256)))

                    (setq current-mode (bufget-u8 uart-buf-rx 4))
                    (if (< current-mode old-current-mode)
                        (progn
                            (setq switch-times (+ switch-times 1))
                            (if (= switch-times 3)
                                (progn
                                    (conf-set 'max-speed (/ medium-speed 3.6))
                                    (print (str-merge "Max speed set to " (to-str medium-speed) " km/h"))
                                    (foc-play-tone 0 1000 15)
                                    (spawn 150 play-stop)
                                )
                            )
                            (if (= switch-times 6)
                                (progn
                                    (conf-set 'max-speed (/ fast-speed 3.6))
                                    (print (str-merge "Max speed set to " (to-str fast-speed) " km/h"))
                                    (foc-play-tone 0 1000 15)
                                    (spawn 150 play-stop)
                                )
                            )
                        )
                    )
                    (setq old-current-mode current-mode)

                    ; Calculate impulses based on speed and wheel diameter
                    ; Get current speed in m/s and convert to km/h*10
                    (let ((speed-ms (get-speed))) {
                        (setq speed-x10 (to-i (* speed-ms 36))) ; Convert m/s to km/h*10
                    })
                    (calculate-impulses)
                    (send-response)

                )
                (progn
                    (print "CRC ERROR - Data is corrupted!")
                    (setq throttle 0)
                    (print uart-buf-rx)
                    (uart-read-bytes uart-buf-rx 1 0)
                    (sleep 0.1)
                )
            )
            (let ((throttle-normalized (/ throttle 300.0))) {
                ;(set-current-rel throttle-normalized)
                ; override ADC1
                (if (and (> throttle-normalized 0.5) (= adc-detached 0`))
                    (progn
                        (setq adc-detached 1)
                        (app-adc-detach 1 2)
                        (print "ADC detached")
                    )
                )
                (if (= adc-detached 1)
                    (progn
                        (app-adc-override 0 throttle-normalized)
                        (print (str-merge "Current set to: " (to-str throttle-normalized)))
                    )
                )
            })
            ; Small delay before next read
            (sleep 0.1)
}))

; CAN event handler for command 100
(defun can-event-handler () {
    (set-mailbox-size 3)
    (loopwhile t
        (recv
            ; Handle standard ID CAN frames
            ((event-can-sid . ((? id) . (? data))) {
                ; Check if command is 100 (either as CAN ID or first byte of data)
                (if (or (= id 100) (and (> (buflen data) 0) (= (bufget-u8 data 0) 100)))
                    (send-cmd100-response-can id)
                )
            })
            ; Handle extended ID CAN frames
            ((event-can-eid . ((? id) . (? data))) {
                ; Check if command is 100 (either as CAN ID or first byte of data)
                (if (or (= id 100) (and (> (buflen data) 0) (= (bufget-u8 data 0) 100)))
                    (send-cmd100-response-can id)
                )
            })
            (_ nil) ; Ignore other events
        )
    )
})

(conf-set 'max-speed (/ slow-speed 3.6))
(spawn 150 read-thd) ; Run reader in its own thread
(event-register-handler (spawn can-event-handler)) ; Register CAN event handler
(event-enable 'event-can-sid) ; Enable standard ID CAN events
(event-enable 'event-can-eid) ; Enable extended ID CAN events