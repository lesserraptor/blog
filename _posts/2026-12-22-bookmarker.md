---
layout: post
title: "bookmarker"
tags: tool, bookmarks
---
i was looking at [pinboard.in](https://pinboard.in/) again. i remember when it was < $20 for a lifetime membership... i sort of wish i had jumped on it back then. i really miss delicious, and this thing is essentially exactly the same as delicious. 

in lieu of spending money on that for right now, i built my own version that uses github as the repository for the links, and github pages to display them. it also produces an RSS feed, cause why not?!

you can see the repo i built here: [bookmarker repo](https://github.com/lesserraptor/bookmarks)

you can see the actual bookmarks page it constructs here: [bookmark page](https://lesserraptor.github.io/bookmarks/) and you can find the atom feed on the github page if you want it.

i created a firefox extension that "bookmarks" a site by pushing it to my github repo. then, after each push, a github action runs to add the bookmark to the page and feed. boom! no server of my own needed, i just use free github. the repo has to be public, but that's fine, i'm posting it on here for you to see anyway!

i'm thinking about other projects i can re-create from the "old web" that i used to love that i might be able to vibe code into a small free github offering. so far i have a blog and a bookmarker.... maybe i need a chat client? or a forum? a guest book? webring? i bet i can get the guestbook and webring to work on github with actions....
