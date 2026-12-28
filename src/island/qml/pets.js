.pragma library

// Name, coat, light parts, pink parts, then: stripes or patch, white parts, eye colour of the cat.
var coats = [
    [["Ginger", "#f0a050", "#fff3e2", "#f7a3a0", 1, 1, 1], ["Grey", "#98a2b2", "#f4f6fa", "#f2aab2", 1, 1, 0], ["Midnight", "#403d4b", "#403d4b", "#c98a98", 0, 0, 1], ["Snow", "#fbf5ee", "#ffffff", "#f7b0b4", 0, 1, 0], ["Cocoa", "#a5744f", "#f7e6d2", "#eda2a0", 1, 1, 1], ["Lilac", "#c6b3ea", "#fbf7ff", "#f5a8c4", 1, 1, 0]],
    [["Golden", "#d9a066", "#fff4e6", "#f0a0a0", 1, 1, 0], ["Honey", "#ecc184", "#fff8ec", "#f2a6a4", 0, 1, 0], ["Chocolate", "#8d5d40", "#f8e8d6", "#e49a98", 0, 1, 0], ["Husky", "#8c97a8", "#ffffff", "#eaa4aa", 0, 1, 0], ["Shadow", "#45424c", "#f6e7d4", "#e09a9c", 0, 1, 0], ["Snow", "#f5ece0", "#ffffff", "#f3aaa8", 1, 1, 0]],
    [["Classic", "#fbf8f5", "#33303a", "#f4a5b0", 0, 1, 0], ["Cocoa", "#fbeedd", "#7b523d", "#f2a59c", 0, 1, 0], ["Russet", "#f0a267", "#5a3027", "#f7b49c", 0, 1, 0], ["Sky", "#f4f9ff", "#5478ac", "#f3a9bb", 0, 1, 0], ["Berry", "#fff4f7", "#b85a80", "#f7a9c0", 0, 1, 0], ["Mint", "#f4fff9", "#3f8576", "#f5adb0", 0, 1, 0]],
    [["Golden", "#e3a45c", "#fff6ea", "#f6b0ae", 0, 1, 0], ["Cream", "#f4dcb2", "#fffaf0", "#f6b2b0", 0, 1, 0], ["Grey", "#a2a8b5", "#f8f9fc", "#f3adb6", 0, 1, 0], ["Cinnamon", "#b57a50", "#fdeedd", "#f0a5a2", 0, 1, 0], ["Snow", "#fdf7ef", "#ffffff", "#f8b4b8", 0, 1, 0], ["Lilac", "#cbb8ec", "#fcf8ff", "#f6aac6", 0, 1, 0]]]
var kinds = ["Cat", "Dog", "Panda", "Hamster"]
var dyes = ["#ff4f6d", "#ff9f43", "#ffd23f", "#4fc978", "#4aa8ff", "#9a7bff", "#ff8fc7", "#f4f4f6"]
var names = ["Mochi", "Coco", "Luna", "Milo", "Bruno", "Kulfi", "Laddoo", "Jalebi", "Momo", "Peanut", "Gulab", "Chiku", "Nori", "Bubbles", "Pepper", "Tofu", "Maple", "Barfi", "Olive", "Pixel", "Sesame", "Waffle", "Simmi", "Golu"]
function coat(k, c) { var l = coats[k] || coats[0]; return l[c] || l[0] }
