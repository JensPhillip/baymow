document.documentElement.classList.add("js"); // Nu må css/site.css vise knapper og kontakt
addEventListener("load", () => window.BaymowKlar || document.documentElement.classList.remove("js")); // men ikke, hvis baymow.js fejler
