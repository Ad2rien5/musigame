function straight (enemy, screen_x_size, screen_y_size)
    return enemy.vx + 100, enemy.vy + 100
end

return {
    straight = straight
}