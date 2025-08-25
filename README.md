# Whisperwind 🌬️🕊️ – Decentralized Content Curation & Messaging

## Description

**Whisperwind** is a **decentralized platform** for **anonymous messaging, content sharing, tipping, and community-driven moderation**.
It empowers users to post encrypted or public content, vote and curate messages, tip creators, and govern categories through **reputation-based incentives**.

## Installation / Deployment

```sh
clarinet check
clarinet deploy
```

## Features

* **User Profiles** → Register with username, bio, reputation system, verified & moderator roles
* **Content Types** → Text, images, links, polls, encrypted messages
* **Voting System** → Upvote, downvote, report, feature votes with weighted reputation influence
* **Reputation Engine** → Rewards for posting, tipping, and upvotes; penalties for reports & bans
* **Tipping System** → Send STX tips to authors with platform fee deduction
* **Category Tracking** → Stats on categories, top contributors, and activity
* **Threads & Replies** → Parent–child message linking and conversation tracking
* **Rate Limiting & Spam Protection** → Message caps per hour per user
* **Moderation** → Flagging, hiding, banning, and featuring content
* **Encrypted Messaging** → Content keys stored per recipient

## Usage

### User

* `register-user(username, bio)` → Register a new user profile
* `update-profile(username, bio)` → Update profile info
* `get-user-profile(user)` → Fetch user data

### Content

* `post-message(title, body, type, category, tags, parent-id, encrypted)` → Post message
* `get-message(id)` / `get-message-content(id)` → Retrieve content
* `get-trending-messages(category, limit)` → (Off-chain indexing suggested)

### Voting & Curation

* `vote-on-message(id, type)` → Cast vote (upvote, downvote, report, feature)
* `get-user-vote(id, voter)` → Check existing vote
* Votes affect **message status** and **author reputation**

### Tipping

* `tip-content(message-id, note)` → Tip author in STX
* Includes **platform fee** + reputation rewards for tipped authors
* `get-message-tips(message-id, tipper)` → View tip record

### Moderation

* `moderate-content(id, new-status)` → Set content as hidden, banned, or featured
* Automated **flag threshold** moderation for excessive reports

### Reputation

* Automatic updates via activity: posts, votes, tips, moderation
* `calculate-user-reputation(user)` → Dynamic rep score
* `get-platform-stats()` → Global counts & thresholds

### Admin

* `promote-moderator(user)` → Promote high-rep users
* `update-platform-settings(min-rep, max-msgs, threshold, fee)` → Update global parameters

---

🕊️ **Whisperwind: Speak freely. Curate together. Moderate with reputation.**
