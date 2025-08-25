;; Whisperwind - Decentralized Content Curation & Messaging Platform
;; A sophisticated system for anonymous messaging, content sharing, and community-driven moderation

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u300))
(define-constant ERR_MESSAGE_NOT_FOUND (err u301))
(define-constant ERR_INVALID_CONTENT (err u302))
(define-constant ERR_USER_NOT_FOUND (err u303))
(define-constant ERR_INSUFFICIENT_REPUTATION (err u304))
(define-constant ERR_ALREADY_VOTED (err u305))
(define-constant ERR_INVALID_VOTE_TYPE (err u306))
(define-constant ERR_MESSAGE_EXPIRED (err u307))
(define-constant ERR_CONTENT_BANNED (err u308))
(define-constant ERR_INVALID_CATEGORY (err u309))
(define-constant ERR_SPAM_DETECTED (err u310))
(define-constant ERR_RATE_LIMITED (err u311))
(define-constant ERR_INVALID_ENCRYPTION (err u312))

;; Content types
(define-constant CONTENT_TEXT u0)
(define-constant CONTENT_IMAGE u1)
(define-constant CONTENT_LINK u2)
(define-constant CONTENT_POLL u3)
(define-constant CONTENT_ENCRYPTED u4)

;; Vote types
(define-constant VOTE_UPVOTE u0)
(define-constant VOTE_DOWNVOTE u1)
(define-constant VOTE_REPORT u2)
(define-constant VOTE_FEATURE u3)

;; Moderation states
(define-constant STATUS_ACTIVE u0)
(define-constant STATUS_FLAGGED u1)
(define-constant STATUS_HIDDEN u2)
(define-constant STATUS_BANNED u3)
(define-constant STATUS_FEATURED u4)

;; Data Variables
(define-data-var next-message-id uint u1)
(define-data-var next-user-id uint u1)
(define-data-var platform-fee uint u100) ;; 1% in basis points
(define-data-var min-reputation-to-post uint u10)
(define-data-var max-messages-per-hour uint u20)
(define-data-var reputation-reward-base uint u5)
(define-data-var moderation-threshold uint u10)
(define-data-var total-platform-revenue uint u0)

;; Data Maps
(define-map messages
    { message-id: uint }
    {
        author: principal,
        content-hash: (string-ascii 64),
        content-type: uint,
        category: (string-ascii 32),
        timestamp: uint,
        upvotes: uint,
        downvotes: uint,
        reports: uint,
        features: uint,
        status: uint,
        parent-id: (optional uint),
        tip-amount: uint,
        encrypted: bool,
        expires-at: (optional uint)
    }
)

(define-map message-content
    { message-id: uint }
    {
        title: (string-utf8 256),
        body: (string-utf8 2048),
        metadata: (string-utf8 512),
        tags: (list 10 (string-ascii 32))
    }
)

(define-map user-profiles
    { user: principal }
    {
        user-id: uint,
        username: (string-ascii 64),
        bio: (string-utf8 256),
        reputation-score: uint,
        total-messages: uint,
        total-upvotes-received: uint,
        total-tips-received: uint,
        joined-at: uint,
        last-activity: uint,
        verified: bool,
        moderator: bool
    }
)

(define-map user-votes
    { message-id: uint, voter: principal }
    {
        vote-type: uint,
        vote-weight: uint,
        voted-at: uint
    }
)

(define-map user-tips
    { message-id: uint, tipper: principal }
    {
        amount: uint,
        tipped-at: uint,
        message: (string-utf8 128)
    }
)

(define-map reputation-history
    { user: principal, activity-id: uint }
    {
        activity-type: (string-ascii 32),
        reputation-change: int,
        timestamp: uint,
        related-message-id: (optional uint)
    }
)

(define-map category-stats
    { category: (string-ascii 32) }
    {
        total-messages: uint,
        total-upvotes: uint,
        active-messages: uint,
        top-contributors: (list 5 principal),
        created-at: uint
    }
)

(define-map user-rate-limits
    { user: principal }
    {
        messages-this-hour: uint,
        hour-start: uint,
        last-post-time: uint
    }
)

(define-map encrypted-keys
    { message-id: uint, recipient: principal }
    {
        encrypted-key: (string-ascii 128),
        created-at: uint
    }
)

(define-map message-threads
    { parent-id: uint }
    {
        reply-count: uint,
        last-reply-time: uint,
        active-participants: (list 20 principal)
    }
)

;; Read-only functions
(define-read-only (get-message (message-id uint))
    (map-get? messages { message-id: message-id })
)

(define-read-only (get-message-content (message-id uint))
    (map-get? message-content { message-id: message-id })
)

(define-read-only (get-user-profile (user principal))
    (map-get? user-profiles { user: user })
)

(define-read-only (get-user-vote (message-id uint) (voter principal))
    (map-get? user-votes { message-id: message-id, voter: voter })
)

(define-read-only (get-message-tips (message-id uint) (tipper principal))
    (map-get? user-tips { message-id: message-id, tipper: tipper })
)

(define-read-only (get-category-stats (category (string-ascii 32)))
    (map-get? category-stats { category: category })
)

(define-read-only (get-platform-stats)
    {
        total-messages: (- (var-get next-message-id) u1),
        total-users: (- (var-get next-user-id) u1),
        platform-revenue: (var-get total-platform-revenue),
        min-reputation: (var-get min-reputation-to-post),
        moderation-threshold: (var-get moderation-threshold)
    }
)

(define-read-only (calculate-user-reputation (user principal))
    (match (map-get? user-profiles { user: user })
        profile
        (let (
            (base-reputation (get reputation-score profile))
            (upvote-bonus (/ (get total-upvotes-received profile) u10))
            (activity-bonus (/ (get total-messages profile) u5))
            (tip-bonus (/ (get total-tips-received profile) u1000))
        )
            (+ (+ (+ base-reputation upvote-bonus) activity-bonus) tip-bonus)
        )
        u0
    )
)

(define-read-only (can-user-post (user principal))
    (let (
        (user-rep (calculate-user-reputation user))
        (rate-limit-data (map-get? user-rate-limits { user: user }))
    )
        (and 
            (>= user-rep (var-get min-reputation-to-post))
            (match rate-limit-data
                limit-info
                (let (
                    (current-hour (/ stacks-block-height u144))
                    (user-hour (/ (get hour-start limit-info) u144))
                )
                    (or 
                        (> current-hour user-hour)
                        (< (get messages-this-hour limit-info) (var-get max-messages-per-hour))
                    )
                )
                true
            )
        )
    )
)

(define-read-only (get-trending-messages (category (string-ascii 32)) (limit uint))
    (let (
        (current-time stacks-block-height)
        (time-threshold (- current-time u1008)) ;; Last week
    )
        ;; Note: This is a simplified version - in practice, you'd need off-chain indexing
        ;; to efficiently query and sort messages by trending score
        (ok "Use off-chain indexing for efficient trending queries")
    )
)

;; Private functions
(define-private (update-rate-limit (user principal))
    (let (
        (current-time stacks-block-height)
        (current-hour (/ current-time u144))
    )
        (match (map-get? user-rate-limits { user: user })
            existing-limit
            (let (
                (user-hour (/ (get hour-start existing-limit) u144))
            )
                (if (> current-hour user-hour)
                    ;; New hour, reset counter
                    (map-set user-rate-limits
                        { user: user }
                        {
                            messages-this-hour: u1,
                            hour-start: current-time,
                            last-post-time: current-time
                        }
                    )
                    ;; Same hour, increment counter
                    (map-set user-rate-limits
                        { user: user }
                        (merge existing-limit {
                            messages-this-hour: (+ (get messages-this-hour existing-limit) u1),
                            last-post-time: current-time
                        })
                    )
                )
            )
            ;; First time posting
            (map-set user-rate-limits
                { user: user }
                {
                    messages-this-hour: u1,
                    hour-start: current-time,
                    last-post-time: current-time
                }
            )
        )
    )
)

(define-private (update-reputation (user principal) (change int) (activity-type (string-ascii 32)) (message-id (optional uint)))
    (match (map-get? user-profiles { user: user })
        profile
        (let (
            (current-rep (get reputation-score profile))
            (new-rep (if (> change 0)
                        (+ current-rep (to-uint change))
                        (if (> current-rep (to-uint (- 0 change)))
                            (- current-rep (to-uint (- 0 change)))
                            u0
                        )
                     ))
        )
            (map-set user-profiles
                { user: user }
                (merge profile { reputation-score: new-rep })
            )
            
            ;; Record reputation change
            (map-set reputation-history
                { user: user, activity-id: stacks-block-height }
                {
                    activity-type: activity-type,
                    reputation-change: change,
                    timestamp: stacks-block-height,
                    related-message-id: message-id
                }
            )
        )
        false ;; User not found
    )
)

(define-private (calculate-vote-weight (voter principal))
    (let (
        (user-rep (calculate-user-reputation voter))
    )
        (if (> user-rep u100)
            (+ u1 (/ user-rep u100))
            u1
        )
    )
)

(define-private (update-message-status (message-id uint))
    (match (map-get? messages { message-id: message-id })
        message-data
        (let (
            (total-reports (get reports message-data))
            (threshold-limit (var-get moderation-threshold))
            (current-status (get status message-data))
        )
            (if (and (>= total-reports threshold-limit) (is-eq current-status STATUS_ACTIVE))
                (begin
                    (map-set messages
                        { message-id: message-id }
                        (merge message-data { status: STATUS_FLAGGED })
                    )
                    ;; Reduce author reputation for flagged content
                    (update-reputation (get author message-data) -10 "content-flagged" (some message-id))
                    STATUS_FLAGGED
                )
                current-status
            )
        )
        STATUS_ACTIVE
    )
)

;; Public functions

;; User Management
(define-public (register-user (username (string-ascii 64)) (bio (string-utf8 256)))
    (let (
        (user-id (var-get next-user-id))
    )
        (asserts! (is-none (map-get? user-profiles { user: tx-sender })) ERR_UNAUTHORIZED)
        
        (map-set user-profiles
            { user: tx-sender }
            {
                user-id: user-id,
                username: username,
                bio: bio,
                reputation-score: u100, ;; Starting reputation
                total-messages: u0,
                total-upvotes-received: u0,
                total-tips-received: u0,
                joined-at: stacks-block-height,
                last-activity: stacks-block-height,
                verified: false,
                moderator: false
            }
        )
        
        (var-set next-user-id (+ user-id u1))
        (ok user-id)
    )
)

(define-public (update-profile (username (string-ascii 64)) (bio (string-utf8 256)))
    (match (map-get? user-profiles { user: tx-sender })
        profile
        (begin
            (map-set user-profiles
                { user: tx-sender }
                (merge profile { 
                    username: username, 
                    bio: bio,
                    last-activity: stacks-block-height
                })
            )
            (ok true)
        )
        ERR_USER_NOT_FOUND
    )
)

;; Content Management
(define-public (post-message 
    (title (string-utf8 256))
    (body (string-utf8 2048))
    (content-type uint)
    (category (string-ascii 32))
    (tags (list 10 (string-ascii 32)))
    (parent-id (optional uint))
    (encrypted bool)
)
    (let (
        (message-id (var-get next-message-id))
        (author-profile (unwrap! (map-get? user-profiles { user: tx-sender }) ERR_USER_NOT_FOUND))
    )
        (asserts! (can-user-post tx-sender) ERR_INSUFFICIENT_REPUTATION)
        (asserts! (<= content-type CONTENT_ENCRYPTED) ERR_INVALID_CONTENT)
        
        ;; Update rate limiting
        (update-rate-limit tx-sender)
        
        ;; Create message
        (map-set messages
            { message-id: message-id }
            {
                author: tx-sender,
                content-hash: "", ;; Would be computed off-chain
                content-type: content-type,
                category: category,
                timestamp: stacks-block-height,
                upvotes: u0,
                downvotes: u0,
                reports: u0,
                features: u0,
                status: STATUS_ACTIVE,
                parent-id: parent-id,
                tip-amount: u0,
                encrypted: encrypted,
                expires-at: none
            }
        )
        
        ;; Store content
        (map-set message-content
            { message-id: message-id }
            {
                title: title,
                body: body,
                metadata: u"",
                tags: tags
            }
        )
        
        ;; Update user stats
        (map-set user-profiles
            { user: tx-sender }
            (merge author-profile {
                total-messages: (+ (get total-messages author-profile) u1),
                last-activity: stacks-block-height
            })
        )
        
        ;; Update category stats
        (match (map-get? category-stats { category: category })
            cat-stats
            (map-set category-stats
                { category: category }
                (merge cat-stats {
                    total-messages: (+ (get total-messages cat-stats) u1),
                    active-messages: (+ (get active-messages cat-stats) u1)
                })
            )
            ;; Create new category
            (map-set category-stats
                { category: category }
                {
                    total-messages: u1,
                    total-upvotes: u0,
                    active-messages: u1,
                    top-contributors: (list tx-sender),
                    created-at: stacks-block-height
                }
            )
        )
        
        ;; Handle thread replies
        (match parent-id
            parent
            (match (map-get? message-threads { parent-id: parent })
                thread-data
                (map-set message-threads
                    { parent-id: parent }
                    (merge thread-data {
                        reply-count: (+ (get reply-count thread-data) u1),
                        last-reply-time: stacks-block-height
                    })
                )
                ;; Create new thread
                (map-set message-threads
                    { parent-id: parent }
                    {
                        reply-count: u1,
                        last-reply-time: stacks-block-height,
                        active-participants: (list tx-sender)
                    }
                )
            )
            true ;; No parent, standalone message
        )
        
        ;; Award reputation for posting
        (update-reputation tx-sender 2 "post-content" (some message-id))
        
        (var-set next-message-id (+ message-id u1))
        (ok message-id)
    )
)

(define-public (vote-on-message (message-id uint) (vote-type uint))
    (let (
        (message-data (unwrap! (map-get? messages { message-id: message-id }) ERR_MESSAGE_NOT_FOUND))
        (voter-profile (unwrap! (map-get? user-profiles { user: tx-sender }) ERR_USER_NOT_FOUND))
        (vote-weight (calculate-vote-weight tx-sender))
    )
        (asserts! (<= vote-type VOTE_FEATURE) ERR_INVALID_VOTE_TYPE)
        (asserts! (is-none (map-get? user-votes { message-id: message-id, voter: tx-sender })) ERR_ALREADY_VOTED)
        (asserts! (not (is-eq tx-sender (get author message-data))) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status message-data) STATUS_ACTIVE) ERR_CONTENT_BANNED)
        
        ;; Record vote
        (map-set user-votes
            { message-id: message-id, voter: tx-sender }
            {
                vote-type: vote-type,
                vote-weight: vote-weight,
                voted-at: stacks-block-height
            }
        )
        
        ;; Update message vote counts
        (let (
            (updated-message
                (if (is-eq vote-type VOTE_UPVOTE)
                    (merge message-data { upvotes: (+ (get upvotes message-data) vote-weight) })
                    (if (is-eq vote-type VOTE_DOWNVOTE)
                        (merge message-data { downvotes: (+ (get downvotes message-data) vote-weight) })
                        (if (is-eq vote-type VOTE_REPORT)
                            (merge message-data { reports: (+ (get reports message-data) vote-weight) })
                            (merge message-data { features: (+ (get features message-data) vote-weight) })
                        )
                    )
                )
            )
        )
            (map-set messages { message-id: message-id } updated-message)
        )
        
        ;; Update author reputation based on vote
        (let (
            (rep-change (if (is-eq vote-type VOTE_UPVOTE)
                           5
                           (if (is-eq vote-type VOTE_DOWNVOTE)
                               -2
                               (if (is-eq vote-type VOTE_REPORT)
                                   -5
                                   10 ;; Feature vote
                               )
                           )
                       ))
        )
            (update-reputation (get author message-data) rep-change "vote-received" (some message-id))
        )
        
        ;; Update voter reputation for participating
        (update-reputation tx-sender 1 "vote-cast" (some message-id))
        
        ;; Check if message should be moderated
        (update-message-status message-id)
        
        (ok true)
    )
)

(define-public (tip-content (message-id uint) (tip-note (string-utf8 128)))
    (let (
        (message-data (unwrap! (map-get? messages { message-id: message-id }) ERR_MESSAGE_NOT_FOUND))
        (tip-amount u1000) ;; 1000 microSTX minimum tip
        (platform-fee-amount (/ (* tip-amount (var-get platform-fee)) u10000))
        (author-amount (- tip-amount platform-fee-amount))
    )
        (asserts! (not (is-eq tx-sender (get author message-data))) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status message-data) STATUS_ACTIVE) ERR_CONTENT_BANNED)
        
        ;; Transfer tip to author
        (try! (stx-transfer? author-amount tx-sender (get author message-data)))
        
        ;; Transfer platform fee
        (try! (stx-transfer? platform-fee-amount tx-sender CONTRACT_OWNER))
        (var-set total-platform-revenue (+ (var-get total-platform-revenue) platform-fee-amount))
        
        ;; Record tip
        (map-set user-tips
            { message-id: message-id, tipper: tx-sender }
            {
                amount: tip-amount,
                tipped-at: stacks-block-height,
                message: tip-note
            }
        )
        
        ;; Update message tip amount
        (map-set messages
            { message-id: message-id }
            (merge message-data { tip-amount: (+ (get tip-amount message-data) tip-amount) })
        )
        
        ;; Update author profile
        (match (map-get? user-profiles { user: (get author message-data) })
            author-profile
            (map-set user-profiles
                { user: (get author message-data) }
                (merge author-profile {
                    total-tips-received: (+ (get total-tips-received author-profile) tip-amount)
                })
            )
            false
        )
        
        ;; Award reputation for receiving tips
        (update-reputation (get author message-data) 10 "tip-received" (some message-id))
        
        (ok true)
    )
)

;; Moderation functions
(define-public (moderate-content (message-id uint) (new-status uint))
    (let (
        (message-data (unwrap! (map-get? messages { message-id: message-id }) ERR_MESSAGE_NOT_FOUND))
        (moderator-profile (unwrap! (map-get? user-profiles { user: tx-sender }) ERR_USER_NOT_FOUND))
    )
        (asserts! (or (get moderator moderator-profile) (is-eq tx-sender CONTRACT_OWNER)) ERR_UNAUTHORIZED)
        (asserts! (<= new-status STATUS_FEATURED) ERR_INVALID_CONTENT)
        
        (map-set messages
            { message-id: message-id }
            (merge message-data { status: new-status })
        )
        
        ;; Award/penalize reputation based on moderation action
        (let (
            (rep-change (if (is-eq new-status STATUS_BANNED)
                           -50
                           (if (is-eq new-status STATUS_FEATURED)
                               20
                               0
                           )
                       ))
        )
            (if (not (is-eq rep-change 0))
                (update-reputation (get author message-data) rep-change "moderated" (some message-id))
                true
            )
        )
        
        (ok true)
    )
)

;; Admin functions
(define-public (promote-moderator (user principal))
    (match (map-get? user-profiles { user: user })
        profile
        (begin
            (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
            (asserts! (>= (calculate-user-reputation user) u500) ERR_INSUFFICIENT_REPUTATION)
            
            (map-set user-profiles
                { user: user }
                (merge profile { moderator: true })
            )
            (ok true)
        )
        ERR_USER_NOT_FOUND
    )
)

(define-public (update-platform-settings 
    (new-min-reputation uint)
    (new-max-messages-per-hour uint)
    (new-moderation-threshold uint)
    (new-platform-fee uint)
)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= new-platform-fee u1000) ERR_INVALID_CONTENT) ;; Max 10% fee
        
        (var-set min-reputation-to-post new-min-reputation)
        (var-set max-messages-per-hour new-max-messages-per-hour)
        (var-set moderation-threshold new-moderation-threshold)
        (var-set platform-fee new-platform-fee)
        (ok true)
    )
)