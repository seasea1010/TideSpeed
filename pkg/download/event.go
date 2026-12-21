package download

type EventKey string

const (
	EventKeyStart    = "start"
	EventKeyPause    = "pause"
	EventKeyProgress = "progress"
	EventKeyError    = "error"
	EventKeyDelete   = "delete"
	EventKeyDone     = "done"
	EventKeyFinally  = "finally"
	// EventKeyVirusTotal fires when an automatic VirusTotal lookup
	// found detections on a finished task.
	EventKeyVirusTotal = "virustotal"
)

type Event struct {
	Key  EventKey
	Task *Task
	Err  error
}
